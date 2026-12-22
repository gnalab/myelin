pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.theme

// A line of chips that doesn't fit folds its last ones into a "+n" chip opening a Menu with the rest;
// `keep` ones (∞, the current one) never fold, and no more than `max` show. `items` are Menu entries;
// `delegate` draws one inline (an item with a plain `property var modelData`), by default a Chip lit
// while checked. A click or a Menu pick emits `picked`. The "+n" chip stands where the first folded one
// would, with a dot while a folded entry has one. The Menu is the island's through `menuHost`
// (IslandState from the view: patterns don't import the island), else its own `menu` (no island, as in a
// test). It closes when nothing folds, when the row hides and when it goes, so the island's never stays
// open over a row that is gone.
Item {
    id: root

    property var items: []
    property var keep: []
    property real max: Infinity
    property var menuHost: null
    property real spacing: Theme.gap
    property Component delegate: Chip {
        property var modelData

        text: modelData?.text ?? ""
        icon.name: modelData?.icon ?? ""
        active: modelData?.checkState === Qt.Checked
        onClicked: root.picked(modelData)
    }
    // The drawn items' Loaders by index, kept from the Repeater's signals: a binding on itemAt() misses
    // items made later
    property var slots: []
    readonly property var list: Array.from(items ?? [])
    // Which items fold and where each one and the "+n" chip stand
    readonly property var plan: fold(width, slots.map(s => s?.implicitWidth ?? 0), measure.implicitWidth)
    readonly property var folded: plan.folded.map(i => list[i])
    readonly property alias menu: menu
    // Its Menu is open (the host's, while it shows this row's spec)
    readonly property bool moreOpen: menuHost !== null ? own.spec !== null && menuHost.menuSpec === own.spec : menu.shown

    signal picked(var entry)

    // { folded: [indices], xs: [x per item], more: x of "+n" }: the last foldable items fold one by one
    // until no more than `max` show and the rest and the chip fit `room`
    function fold(room: real, widths: var, moreWidth: real): var {
        const n = widths.length;
        const out = new Set();
        const shown = () => n - out.size;
        const used = () => {
            let w = 0, shown = 0;
            for (let i = 0; i < n; i++) {
                if (!out.has(i)) {
                    w += widths[i];
                    shown++;
                }
            }
            const parts = shown + (out.size > 0 ? 1 : 0);
            return w + (out.size > 0 ? moreWidth : 0) + Math.max(0, parts - 1) * spacing;
        };
        for (let i = n - 1; i >= 0 && (used() > room || shown() > max); i--) {
            if (keep.indexOf(list[i]) < 0)
                out.add(i);
        }
        const xs = [];
        let x = 0, more = -1;
        for (let i = 0; i < n; i++) {
            if (out.has(i)) {
                if (more < 0) {
                    more = x;
                    x += moreWidth + spacing;
                }
                xs.push(0);
            } else {
                xs.push(x);
                x += widths[i] + spacing;
            }
        }
        return {
            folded: Array.from(out).sort((a, b) => a - b),
            xs: xs,
            more: more
        };
    }

    // The folded ones' Menu opens under "+n" (nothing while none fold)
    function openMore(): void {
        if (folded.length === 0 || moreOpen)
            return;
        if (menuHost === null) {
            menu.open();
            return;
        }
        own.spec = {
            anchorItem: more,
            entries: root.folded,
            onPick: e => root.picked(e)
        };
        menuHost.openMenu(own.spec);
    }

    // "+n" pressed: its Menu opens, or closes when open
    function toggleMore(): void {
        if (!moreOpen)
            openMore();
        else
            closeMore();
    }

    // Its Menu closes (the host's only while it shows this row's)
    function closeMore(): void {
        if (!moreOpen)
            return;
        if (menuHost !== null)
            menuHost.closeMenu();
        else
            menu.close();
    }

    onFoldedChanged: if (folded.length === 0)
        closeMore()
    onVisibleChanged: if (!visible)
        closeMore()
    Component.onDestruction: closeMore()

    Layout.fillWidth: true
    implicitWidth: slots.reduce((w, s) => w + (s?.implicitWidth ?? 0), 0) + Math.max(0, slots.length - 1) * spacing
    implicitHeight: Math.max(Theme.controlHeight, ...slots.map(s => s?.implicitHeight ?? 0))

    Repeater {
        id: repeater

        model: root.list

        Loader {
            id: slot

            required property var modelData
            required property int index

            x: root.plan.xs[index] ?? 0
            // (no parent while the row is torn down)
            anchors.verticalCenter: parent?.verticalCenter
            visible: !root.plan.folded.includes(index)
            sourceComponent: root.delegate

            Binding {
                target: slot.item
                property: "modelData"
                value: slot.modelData
            }
        }

        onItemAdded: (i, item) => {
            const s = root.slots.slice();
            s[i] = item;
            root.slots = s;
        }
        onItemRemoved: (i, item) => root.slots = root.slots.filter(s => s !== item)
    }

    QtObject {
        id: own

        // What it last handed the host
        property var spec: null
    }

    // As wide as the "+n" chip with the most digits it can need
    Chip {
        id: measure

        visible: false
        text: "+" + root.list.length
    }

    Chip {
        id: more

        x: root.plan.more
        anchors.verticalCenter: parent.verticalCenter
        visible: root.plan.folded.length > 0
        text: "+" + root.plan.folded.length
        dot: root.folded.some(e => e?.dot === true)
        menuOpen: root.moreOpen
        onClicked: root.toggleMore()
    }

    Menu {
        id: menu

        x: more.x
        y: root.height + Theme.gapSmall
        z: 1
        entries: root.folded
        onPicked: entry => root.picked(entry)
    }
}

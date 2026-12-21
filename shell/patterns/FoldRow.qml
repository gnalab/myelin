pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.theme

// A line of chips or buttons that doesn't fit folds its last ones into a
// "+n" chip, which opens a Menu with the rest; the `keep` ones (∞, the
// current one) never fold. `max`: no more than this many show (the last
// others fold too). `items` are entries as a Menu takes them (text, icon,
// detail, checkState, dot, ...); `delegate` draws one inline (an item with a
// plain `property var modelData`, which the row sets): by default a Chip,
// lit while the entry is checked, whose click emits `picked`. The folded
// ones are `folded`, in order; the "+n" chip stands where the first of them
// would, with a dot while a folded entry has one (a player playing in the
// background), lit while its Menu is open. A pick from its Menu emits
// `picked` too. The Menu: the island's, through `menuHost` (IslandState,
// handed in by the view: openMenu(spec), closeMenu(), menuSpec; patterns
// don't import the island), else its own `menu`, under the chip inside the
// row (a row with no island, as in a test). Its Menu closes when nothing
// is folded any more, when the row hides and when it goes (the island's
// would stay open over a row that is gone).
Item {
    id: root

    readonly property string piece: "FoldRow"

    property var items: []
    property var keep: []
    property real max: Infinity
    property var menuHost: null
    property real spacing: Theme.gap
    property Component delegate: Chip {
        property var modelData

        text: modelData?.text ?? ""
        icon: modelData?.icon ?? ""
        active: modelData?.checkState === Qt.Checked
        onClicked: root.picked(modelData)
    }
    // The drawn items (their Loaders), by index: kept from the Repeater's
    // signals, since a binding on itemAt() misses items made later
    property var slots: []
    readonly property var list: Array.from(items ?? [])
    // Which items fold and where each one and the "+n" chip stand
    readonly property var plan: fold(width, slots.map(s => s?.implicitWidth ?? 0), measure.implicitWidth)
    readonly property var folded: plan.folded.map(i => list[i])
    readonly property alias menu: menu
    // Its Menu is open (the host's, while it shows this row's spec)
    readonly property bool moreOpen: menuHost !== null ? own.spec !== null && menuHost.menuSpec === own.spec : menu.shown

    signal picked(var entry)

    // { folded: [indices], xs: [x per item], more: x of the "+n" chip }.
    // The last items that may fold fold one by one until no more than `max`
    // show and the rest and the chip (`moreWidth`, wide enough for any
    // count) fit `room`.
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
            menu.open(more);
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

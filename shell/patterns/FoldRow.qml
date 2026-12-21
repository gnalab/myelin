pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.theme

// A line of chips or buttons that doesn't fit folds its last ones into a
// "+n" chip, which opens a Menu with the rest; the `keep` ones (∞, the
// current one) never fold. `items` are entries as a Menu takes them (text,
// icon, detail, checkState, ...); `delegate` draws one inline (an item with
// a plain `property var modelData`, which the row sets): by default a Chip, lit while the entry is checked, whose
// click emits `picked`. The folded ones are `folded`, in order; the "+n"
// chip stands where the first of them would. A pick from its Menu emits
// `picked` too. The Menu opens under the chip, inside the row, until the
// island hosts menus.
Item {
    id: root

    readonly property string piece: "FoldRow"

    property var items: []
    property var keep: []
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

    signal picked(var entry)

    // { folded: [indices], xs: [x per item], more: x of the "+n" chip }.
    // The last items that may fold fold one by one until the rest and the
    // chip (`moreWidth`, wide enough for any count) fit `room`.
    function fold(room: real, widths: var, moreWidth: real): var {
        const n = widths.length;
        const out = new Set();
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
        for (let i = n - 1; i >= 0 && used() > room; i--) {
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
            anchors.verticalCenter: parent.verticalCenter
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
        active: menu.shown
        onClicked: menu.shown ? menu.close() : menu.open(more)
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

pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.theme

// One zone of the bar: its parts in a row in settings order, Theme.barGap apart. `budget`: the widest its parts may get before
// the bar passes barMaxWidth, read only by the zone holding the folding part (foldAt; -1 elsewhere).
// `room`: the widest the zone may draw; each part gets what the others leave (BarPart.maxWidth), which a
// part that gives way (the clock) elides to. Budget and room count natural widths, never the given-way ones.
Item {
    id: zone

    required property var names
    // A Component of a BarPart each; null for a module's part while its module is off
    required property var parts
    property real budget: 0
    property int foldAt: -1
    property real room: Infinity

    // The wheel over the workspace dots
    signal scrolled(event: WheelEvent)

    // Kept as the Repeater adds and removes them (bindings reading itemAt() miss slots that come later)
    property var slotList: []

    // Shown slots' natural widths and the gaps between them
    readonly property real naturalWidth: {
        let w = 0;
        let n = 0;
        for (let i = 0; i < slotList.length; i++) {
            const slot = slotList[i] as Slot;
            if (slot && slot.shown) {
                n++;
                w += slot.naturalWidth;
            }
        }
        return n === 0 ? 0 : w + Theme.barGap * (n - 1);
    }
    // The budget less the other shown parts' natural widths, the gaps and its own divider. Never reads its own
    // slot's width or the zone's (a binding loop).
    readonly property real foldRoom: foldAt < 0 ? 0 : roomAt(foldAt, budget, true)

    // `total` less the other shown slots (natural or drawn widths), the gaps and its own divider
    function roomAt(index: int, total: real, natural: bool): real {
        let others = 0;
        let n = 1;
        for (let i = 0; i < slotList.length; i++) {
            const slot = slotList[i] as Slot;
            if (!slot || i === index)
                continue;
            if (slot.shown) {
                n++;
                others += natural ? slot.naturalWidth : slot.implicitWidth;
            }
        }
        const own = slotList[index] as Slot;
        const divider = own && own.ruled ? 1 + Theme.barGap : 0;
        return total - others - Theme.barGap * (n - 1) - divider;
    }
    // 0 without the folding part here
    readonly property int foldCount: {
        const own = foldAt < 0 ? null : slotList[foldAt] as Slot;
        return own && own.part ? own.part.count : 0;
    }

    // Between a status part and a non-status one
    function ruledAt(index: int): bool {
        const here = slotList[index] as Slot;
        for (let i = index - 1; here && i >= 0; i--) {
            const before = slotList[i] as Slot;
            if (before && before.shown)
                return before.status !== here.status;
        }
        return false;
    }

    anchors.top: parent.top
    anchors.bottom: parent.bottom
    implicitWidth: row.implicitWidth

    Row {
        id: row

        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.barGap

        Repeater {
            id: slots

            model: zone.names
            onItemAdded: (index, item) => {
                const all = zone.slotList.slice();
                all.splice(index, 0, item);
                zone.slotList = all;
            }
            onItemRemoved: (index, item) => zone.slotList = zone.slotList.filter(s => s !== item)

            Slot {
                id: slot

                owner: zone

                Binding {
                    target: slot.part
                    property: "maxWidth"
                    value: zone.roomAt(slot.index, zone.room, false)
                }
            }
        }
    }

    // The vertical wheel only
    WheelHandler {
        target: null
        enabled: zone.names.includes("workspaces")
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => zone.scrolled(event)
    }
}

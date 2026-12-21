pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// The Bluetooth tab's body: the paired devices in a list of `rowsRoom`
// (kept with fewer while `rowsFixed`), each with its type's glyph, its state
// (Connected, Paired; a busy one's progress) and its battery; under the
// pointer Forget and Connect, or Disconnect; a pairing one offers Cancel
// without the pointer. Then the action row "Pair new device": pressed, it
// becomes the head of its box (design "General rules" J), which searches
// ("Searching" on its second line) with Done at its end; Visible is the
// box's first row, a named switch, on while the box opens (Bluez.search()
// makes the machine visible) so a phone can find this computer, and
// switchable there; then the devices found, not paired, in a list of the
// same room. Done ends the search and the visibility, and closes the box; a
// device pairing keeps it open. A pairing request for a device of the box
// opens at its row, inside the box (PairBox); any other comes in at the
// end of the panel (the view's). Off, blocked or no devices: an EmptyState
// in the list's room. Past the panel's maximum the lists' rooms unfold into
// the panel's body (General rules L).
ColumnLayout {
    id: root

    required property PanelView panel
    // The Bluetooth tab shows
    property bool shown: false
    property real rowsRoom: 0
    property bool rowsFixed: true
    // The most this part may take of the panel's body
    property real room: Infinity
    // Pair new device was pressed (until Done)
    property bool pressed: false

    readonly property bool listOpen: shown && Bluez.enabled
    // The two parts, in Bluez.devices' order
    readonly property var pairedDevices: Bluez.devices.filter(d => d.paired)
    readonly property var nearbyDevices: Bluez.devices.filter(d => !d.paired)
    // The Pair new device box: pressed, searching, or a device of it pairing
    // from here (a request a device sends unasked doesn't open it)
    readonly property bool boxOpen: listOpen && (pressed || Bluez.searching || nearbyDevices.some(d => d.pairing))
    // The open request is for a device of the open box: it opens at its row
    readonly property bool requestNested: boxOpen && Bluez.requestKind !== "" && Bluez.requestKind !== "service" && nearbyDevices.some(d => Bluez.isPairing(d))
    readonly property bool emptyWanted: shown && (!listOpen || pairedDevices.length === 0 && !boxOpen)

    // BlueZ's device icon names (from its class or appearance) as a Lucide
    // icon and the type line of a device not paired; any other name gets
    // the Bluetooth glyph and no line
    readonly property var deviceTypes: ({
            "audio-headset": [Icons.headphones, "Headset"],
            "audio-headphones": [Icons.headphones, "Headphones"],
            "audio-card": [Icons.speaker, "Speaker"],
            "input-mouse": [Icons.mouse, "Mouse"],
            "input-keyboard": [Icons.keyboard, "Keyboard"],
            "input-gaming": [Icons.gamepad2, "Game controller"],
            "input-tablet": [Icons.tablet, "Tablet"],
            "phone": [Icons.smartphone, "Phone"],
            "computer": [Icons.laptop, "Computer"],
            "video-display": [Icons.monitor, "Display"],
            "multimedia-player": [Icons.music, "Media player"],
            "camera-photo": [Icons.camera, "Camera"],
            "camera-video": [Icons.camera, "Camera"],
            "printer": [Icons.printer, "Printer"]
        })

    // The lists folded, and the rest of this part (the box's own lines)
    readonly property real pairedFolded: pairedDevices.length === 0 ? 0 : rowsFixed ? rowsRoom : Math.min(paired.contentHeight, rowsRoom)
    readonly property real nearbyFolded: Math.min(nearby.contentHeight, rowsRoom)
    readonly property real boxRest: boxHead.implicitHeight + visibleRow.implicitHeight + (nearbyDevices.length > 0 ? divider.implicitHeight : 0) + 3 * Theme.rowGap + 2 * Theme.groupPadding
    readonly property real restHeight: (emptyWanted ? (rowsFixed ? empty.Layout.preferredHeight : empty.implicitHeight) + spacing : 0) + (listOpen && !boxOpen ? pairRow.implicitHeight + spacing : 0) + (boxOpen ? boxRest + spacing : 0)
    // Past the panel's maximum: the lists as tall as their rows, the
    // panel's body the one scroll
    readonly property bool unfolded: listOpen && pairedFolded + (boxOpen ? nearbyFolded : 0) + restHeight > room + 0.5

    // Pair new device: the box opens and the search starts (visible
    // meanwhile)
    function search(): void {
        pressed = true;
        Bluez.search();
        Qt.callLater(showBox);
    }

    // Done: the search and the visibility end, the box closes
    function finish(): void {
        pressed = false;
        Bluez.finishSearch();
    }

    // The box from its head (past the maximum, in the panel's body)
    function showBox(): void {
        panel.bodyScroll.settle();
        panel.bodyScroll.reveal(box, false);
    }

    // A request that opened at its device's row shows whole: in the found
    // devices' list, and past the maximum in the panel's body
    function showRequest(): void {
        if (!requestNested)
            return;
        let slot = null;
        for (let i = 0; i < nearbyRows.count; i++) {
            const s = nearbyRows.itemAt(i) as InView;
            if (s && s.nests)
                slot = s;
        }
        if (slot === null)
            return;
        panel.bodyScroll.settle();
        nearby.settle();
        if (unfolded)
            panel.bodyScroll.reveal(slot, false);
        else
            nearby.reveal(slot, false);
    }

    // The panel closed: the lists back at the top, the Code field empty
    function forget(): void {
        paired.contentY = 0;
        nearby.contentY = 0;
        for (let i = 0; i < nearbyRows.count; i++)
            (nearbyRows.itemAt(i) as InView)?.clear();
    }

    // The nested request's Code field, while it shows
    function codeField(): Item {
        for (let i = 0; i < nearbyRows.count; i++) {
            const f = (nearbyRows.itemAt(i) as InView)?.codeField() ?? null;
            if (f)
                return f;
        }
        return null;
    }

    Layout.fillWidth: true
    visible: shown
    spacing: Theme.rowGap

    onShownChanged: {
        if (!shown)
            pressed = false;
    }
    onRequestNestedChanged: {
        if (requestNested)
            Qt.callLater(showRequest);
    }
    onUnfoldedChanged: Qt.callLater(showRequest)

    // A device's row, lit while connected (its buttons only under the
    // pointer, so the battery shows); a row cut by its list's edge past its
    // middle has no icon (the software renderer draws icons past a clip)
    component BtRow: ItemRow {
        id: device

        required property var d
        property bool iconShown: true
        readonly property bool busy: Bluez.busy(d)
        // [icon, type line]
        readonly property var type: root.deviceTypes[d.icon] ?? [Icons.bluetooth, ""]

        // Two lines high with one line too: as high as a Wi-Fi row
        implicitHeight: Theme.rowHeightTall
        selected: d.connected
        actionsOnSelect: false
        title: d.name
        subtitle: Bluez.stateText(d) || type[1]
        onClicked: Bluez.toggle(d)

        lead: Icon {
            opacity: device.iconShown ? 1 : 0
            path: device.type[0]
            color: device.d.connected ? Theme.accentInk : Theme.inkDim
        }

        // The battery; a pairing device's Cancel, without the pointer
        trailing: [
            Label {
                visible: device.d.batteryAvailable && !Bluez.isPairing(device.d)
                text: Format.percent(device.d.battery)
                role: "secondary"
                fit: "value"
                tabular: true
            },
            Button {
                visible: Bluez.isPairing(device.d)
                text: "Cancel"
                onClicked: Bluez.cancelPairing(device.d)
            }
        ]

        actions: [
            Button {
                visible: device.d.paired && !Bluez.isPairing(device.d)
                text: "Forget"
                onClicked: Bluez.forget(device.d)
            },
            Button {
                visible: !device.d.connected && !device.busy
                text: "Connect"
                onClicked: Bluez.toggle(device.d)
            },
            Button {
                visible: device.d.connected && !device.busy
                text: "Disconnect"
                onClicked: Bluez.toggle(device.d)
            }
        ]
    }

    // A row of a list (`flick`), drawn only while some of it is in view;
    // keeps its height either way. Unfolded, the whole list is in view.
    component InView: Item {
        id: slot

        required property var modelData
        property Flickable flick
        readonly property bool inView: root.unfolded || y + height > flick.contentY && y < flick.contentY + flick.height
        readonly property bool middleIn: root.unfolded || y + height / 2 >= flick.contentY && y + height / 2 < flick.contentY + flick.height
        // The open request is for this device: it opens here
        readonly property bool nests: root.requestNested && Bluez.isPairing(modelData)

        function clear(): void {
            (request.item as NestedRequest)?.box.clear();
        }

        function codeField(): Item {
            const p = (request.item as NestedRequest)?.box ?? null;
            return p && p.codeOpen ? p.code : null;
        }

        Layout.fillWidth: true
        implicitHeight: nests ? request.implicitHeight : row.implicitHeight

        BtRow {
            id: row

            width: parent.width
            visible: slot.inView && !slot.nests
            d: slot.modelData
            iconShown: slot.middleIn
        }

        // The request at its row, parted from the rows around it
        Loader {
            id: request

            width: parent.width
            active: slot.nests
            visible: active && slot.inView

            sourceComponent: NestedRequest {
                lead: (root.deviceTypes[slot.modelData.icon] ?? [Icons.bluetooth])[0]
            }
        }
    }

    // The request at its device's row, Dividers above and below
    component NestedRequest: ColumnLayout {
        property alias lead: pairBox.lead
        readonly property alias box: pairBox

        spacing: 0

        Divider {}

        PairBox {
            id: pairBox

            nested: true
        }

        Divider {}
    }

    // Off, blocked, or no devices; as high as the list while fixed (and Pair
    // new device's row with it while the radio is off)
    EmptyState {
        id: empty

        Layout.preferredHeight: root.rowsFixed ? root.rowsRoom + (root.listOpen ? 0 : root.spacing + pairRow.implicitHeight) : -1
        visible: root.emptyWanted
        text: Bluez.blocked ? "Bluetooth is blocked" : !Bluez.enabled ? "Bluetooth is off" : "No devices"
        reason: Bluez.blocked ? "A hardware switch or rfkill turned it off" : ""
    }

    // The paired devices; every row made (a short list)
    ScrollBox {
        id: paired

        Layout.preferredHeight: root.unfolded ? contentHeight : root.pairedFolded
        visible: root.listOpen && root.pairedDevices.length > 0
        room: root.unfolded ? Infinity : root.rowsRoom
        spacing: Theme.rowGap

        Repeater {
            model: ScriptModel {
                values: root.pairedDevices
            }

            delegate: InView {
                flick: paired.flick
            }
        }
    }

    // A search for new devices: the list's last row, an action that opens in
    // place
    ItemRow {
        id: pairRow

        visible: root.listOpen && !root.boxOpen
        action: true
        title: "Pair new device"
        onClicked: root.search()
    }

    // Pair new device pressed: its row the head of its box, Visible its
    // first row, then the devices found
    Box {
        id: box

        kind: "open"
        visible: root.boxOpen

        ItemRow {
            id: boxHead

            clickable: false
            title: "Pair new device"
            subtitle: Bluez.searching ? "Searching" : ""

            lead: Icon {
                path: Bluez.searching ? Icons.bluetoothSearching : Icons.bluetooth
                color: Theme.accentInk
            }

            trailing: Button {
                text: "Done"
                onClicked: root.finish()
            }
        }

        // A named switch in a list is a row (Connect C)
        ItemRow {
            id: visibleRow

            clickable: false
            title: "Visible to other devices"
            // What the switch does (its state is the switch's)
            subtitle: "Other devices can find this computer"

            lead: Icon {
                path: Icons.eye
                color: Theme.inkDim
            }

            trailing: Switch {
                name: "Visible"
                checked: Bluez.visible
                onToggled: Bluez.setVisible(!Bluez.visible)
            }
        }

        Divider {
            id: divider

            visible: root.nearbyDevices.length > 0
        }

        ScrollBox {
            id: nearby

            Layout.preferredHeight: root.unfolded ? contentHeight : root.nearbyFolded
            visible: root.nearbyDevices.length > 0
            room: root.unfolded ? Infinity : root.rowsRoom
            spacing: Theme.rowGap
            ground: Theme.selection

            Repeater {
                id: nearbyRows

                model: ScriptModel {
                    values: root.nearbyDevices
                }

                delegate: InView {
                    flick: nearby.flick
                }
            }
        }
    }
}

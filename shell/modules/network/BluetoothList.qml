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

// The Bluetooth tab's body: the paired devices in `rowsRoom`, then "Pair new
// device", whose box searches with a Visible switch and lists the devices found.
// A pairing request for one of those opens at its row (PairBox).
ColumnLayout {
    id: root

    required property PanelView panel
    property bool shown: false
    property real rowsRoom: 0
    property bool rowsFixed: true
    // The most this part may take of the panel's body
    property real room: Infinity
    // Until Done
    property bool pressed: false

    readonly property bool listOpen: shown && Bluez.enabled
    readonly property var pairedDevices: Bluez.devices.filter(d => d.paired)
    readonly property var nearbyDevices: Bluez.devices.filter(d => !d.paired)
    // A request a device sends unasked doesn't open the box
    readonly property bool boxOpen: listOpen && (pressed || Bluez.searching || nearbyDevices.some(d => d.pairing))
    readonly property bool requestNested: boxOpen && Bluez.requestKind !== "" && Bluez.requestKind !== "service" && nearbyDevices.some(d => Bluez.isPairing(d))
    readonly property bool emptyWanted: shown && (!listOpen || pairedDevices.length === 0 && !boxOpen)

    // BlueZ's icon names as [Lucide icon, type line]; others: the Bluetooth glyph
    readonly property var deviceTypes: ({
            "audio-headset": ["headphones", "Headset"],
            "audio-headphones": ["headphones", "Headphones"],
            "audio-card": ["speaker", "Speaker"],
            "input-mouse": ["mouse", "Mouse"],
            "input-keyboard": ["keyboard", "Keyboard"],
            "input-gaming": ["gamepad-2", "Game controller"],
            "input-tablet": ["tablet", "Tablet"],
            "phone": ["smartphone", "Phone"],
            "computer": ["laptop", "Computer"],
            "video-display": ["monitor", "Display"],
            "multimedia-player": ["music", "Media player"],
            "camera-photo": ["camera", "Camera"],
            "camera-video": ["camera", "Camera"],
            "printer": ["printer", "Printer"]
        })

    readonly property real pairedFolded: pairedDevices.length === 0 ? 0 : rowsFixed ? rowsRoom : Math.min(paired.contentHeight, rowsRoom)
    readonly property real nearbyFolded: Math.min(nearby.contentHeight, rowsRoom)
    readonly property real boxRest: boxHead.implicitHeight + visibleRow.implicitHeight + (nearbyDevices.length > 0 ? divider.implicitHeight : 0) + 3 * Theme.rowGap + 2 * Theme.groupPadding
    readonly property real restHeight: (emptyWanted ? (rowsFixed ? empty.Layout.preferredHeight : empty.implicitHeight) + spacing : 0) + (listOpen && !boxOpen ? pairRow.implicitHeight + spacing : 0) + (boxOpen ? boxRest + spacing : 0)
    // Past the panel's maximum the panel's body is the one scroll
    readonly property bool unfolded: listOpen && pairedFolded + (boxOpen ? nearbyFolded : 0) + restHeight > room + 0.5

    function search(): void {
        pressed = true;
        Bluez.search();
        Qt.callLater(showBox);
    }

    function finish(): void {
        pressed = false;
        Bluez.finishSearch();
    }

    function showBox(): void {
        panel.bodyScroll.settle();
        // Its head only: the rows above stay put
        panel.bodyScroll.reveal(boxHead, false);
    }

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

    function forget(): void {
        paired.contentY = 0;
        nearby.contentY = 0;
        for (let i = 0; i < nearbyRows.count; i++)
            (nearbyRows.itemAt(i) as InView)?.clear();
    }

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

    // Buttons only under the pointer, so the battery shows
    component BtRow: ItemRow {
        id: device

        required property var d
        property bool iconShown: true
        readonly property bool busy: Bluez.busy(d)
        // [icon, type line]
        readonly property var type: root.deviceTypes[d.icon] ?? ["bluetooth", ""]

        // Two lines high even with one: as high as a Wi-Fi row
        implicitHeight: Theme.rowHeightTall
        selected: d.connected
        actionsOnSelect: false
        title: d.name
        subtitle: Bluez.stateText(d) || type[1]
        onClicked: Bluez.toggle(d)

        lead: Icon {
            opacity: device.iconShown ? 1 : 0
            name: device.type[0]
            color: device.d.connected ? Theme.accentInk : Theme.inkDim
        }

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

    // Drawn only while in view (the software renderer draws icons past a clip); keeps its height
    component InView: Item {
        id: slot

        required property var modelData
        property Flickable flick
        readonly property bool inView: root.unfolded || y + height > flick.contentY && y < flick.contentY + flick.height
        readonly property bool middleIn: root.unfolded || y + height / 2 >= flick.contentY && y + height / 2 < flick.contentY + flick.height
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

        Loader {
            id: request

            width: parent.width
            active: slot.nests
            visible: active && slot.inView

            sourceComponent: NestedRequest {
                lead: (root.deviceTypes[slot.modelData.icon] ?? ["bluetooth"])[0]
            }
        }
    }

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

    EmptyState {
        id: empty

        Layout.preferredHeight: root.rowsFixed ? root.rowsRoom + (root.listOpen ? 0 : root.spacing + pairRow.implicitHeight) : -1
        visible: root.emptyWanted
        text: Bluez.blocked ? "Bluetooth is blocked" : !Bluez.enabled ? "Bluetooth is off" : "No devices"
        reason: Bluez.blocked ? "A hardware switch or rfkill turned it off" : ""
    }

    ScrollBox {
        id: paired

        // Unfolding never shrinks it: what is under it stays put
        Layout.preferredHeight: root.unfolded ? Math.max(contentHeight, root.pairedFolded) : root.pairedFolded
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

    ItemRow {
        id: pairRow

        visible: root.listOpen && !root.boxOpen
        action: true
        title: "Pair new device"
        onClicked: root.search()
    }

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
                name: Bluez.searching ? "bluetooth-searching" : "bluetooth"
                color: Theme.accentInk
            }

            trailing: Button {
                text: "Done"
                onClicked: root.finish()
            }
        }

        ItemRow {
            id: visibleRow

            clickable: false
            title: "Visible to other devices"
            subtitle: "Other devices can find this computer"

            lead: Icon {
                name: "eye"
                color: Theme.inkDim
            }

            trailing: Switch {
                name: "Visible"
                checked: Bluez.visible
                onClicked: Bluez.setVisible(!Bluez.visible)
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

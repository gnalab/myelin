pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.ui.controls
import qs.island
import qs.lib
import qs.ui.patterns
import qs.theme
import qs.ui.widgets

// Bluetooth tab body: the paired devices (a ListBox), then "Pair new device", whose box searches with a
// Visible switch and lists the devices found. A pairing request for one of those opens in its row's place as
// an open Box (PairRequest its head, PairBox): one item of this list's, shown in the pairing device's delegate,
// so a typed code stays while the delegate goes. A Section without a title: its rows rowGap apart.
Section {
    id: root

    required property PanelView panel
    property bool shown: false
    // Until Done
    property bool pressed: false

    readonly property bool listOpen: shown && Bluez.enabled
    readonly property var pairedDevices: Bluez.devices.filter(d => d.paired)
    readonly property var nearbyDevices: Bluez.devices.filter(d => !d.paired)
    // A request a device sends unasked doesn't open the box
    readonly property bool boxOpen: listOpen && (pressed || Bluez.searching || nearbyDevices.some(d => d.pairing))
    readonly property bool requestNested: boxOpen && Bluez.requestKind !== "" && Bluez.requestKind !== "service" && nearbyDevices.some(d => Bluez.isPairing(d))
    // Kept while the Pair box is open: what is above the box stays put
    readonly property bool emptyWanted: shown && (!listOpen || pairedDevices.length === 0)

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

    // The device a nested request is for (-1: none)
    function requestIndex(): int {
        return requestNested ? nearbyDevices.findIndex(d => Bluez.isPairing(d)) : -1;
    }

    function showRequest(): void {
        const i = requestIndex();
        if (i < 0)
            return;
        // Its delegate made, so the box shows in it; the list laid out first, then the body it grows
        nearby.forceLayout();
        if (nearby.itemAtIndex(i) === null)
            nearby.positionViewAtIndex(i, ListView.Visible);
        panel.bodyScroll.settle();
        // In the list's view, then the body's while that scrolls too
        nearby.revealItem(requestBox);
    }

    function forget(): void {
        paired.positionViewAtBeginning();
        nearby.positionViewAtBeginning();
        requestForm.clear();
    }

    function codeField(): Item {
        return requestNested && requestForm.codeOpen ? requestForm.code : null;
    }

    visible: shown

    // Shown: a nested request in view
    onShownChanged: {
        if (shown)
            Qt.callLater(showRequest);
        else
            pressed = false;
    }
    onRequestNestedChanged: {
        if (requestNested)
            Qt.callLater(showRequest);
    }

    // Buttons only under the pointer, so the battery shows
    component BtRow: ItemRow {
        id: device

        required property var d
        readonly property bool busy: Bluez.busy(d)
        readonly property var type: root.deviceTypes[d.icon] ?? ["bluetooth", ""]

        selected: d.connected
        actionsOnSelect: false
        title: d.name
        subtitle: Bluez.stateText(d) || type[1]
        onClicked: Bluez.toggle(d)

        glyph: device.type[0]
        glyphColor: device.d.connected ? Theme.accentInk : Theme.inkDim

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

    // A device found; while a request for it is nested the request's box in its place, as tall as the box.
    // The box stays this list's: the delegate going leaves the box and a typed code, without a parent until
    // the device's delegate takes it again.
    component NearbySlot: Item {
        id: slot

        required property var modelData
        readonly property bool nests: root.requestNested && Bluez.isPairing(modelData)
        readonly property Item shown: nests ? requestBox : row

        // Answered, the box leaves the row: the list reveals it no more
        onNestsChanged: {
            if (!nests && requestBox.parent === slot)
                requestBox.parent = null;
        }

        implicitWidth: ListView.view.width
        implicitHeight: shown.implicitHeight

        BtRow {
            id: row

            width: parent.width
            visible: !slot.nests
            d: slot.modelData
        }

        Binding {
            when: slot.nests
            target: requestBox
            property: "parent"
            value: slot
            restoreMode: Binding.RestoreNone
        }

        Binding {
            when: slot.nests
            target: requestBox
            property: "width"
            value: slot.width
            restoreMode: Binding.RestoreNone
        }
    }

    EmptyState {
        id: empty

        standsFor: paired
        visible: root.emptyWanted
        text: Bluez.blocked ? "Bluetooth is blocked" : !Bluez.enabled ? "Bluetooth is off" : "No devices"
        reason: Bluez.blocked ? "A hardware switch or rfkill turned it off" : ""
    }

    ListBox {
        id: paired

        lines: 2
        visible: root.listOpen && root.pairedDevices.length > 0
        values: root.pairedDevices

        delegate: BtRow {
            required property var modelData

            width: ListView.view.width
            d: modelData
        }
    }

    ItemRow {
        id: pairRow

        visible: root.listOpen && !root.boxOpen
        action: true
        title: "Pair new device"
        onClicked: root.search()
    }

    // In the Pair new device row's place
    Box {
        id: box

        kind: "open"
        temporary: true
        standsFor: pairRow
        visible: root.boxOpen

        // An action row: one line, its state in the end slot
        head: ItemRow {
            id: boxHead

            clickable: false
            title: "Pair new device"

            glyph: Bluez.searching ? "bluetooth-searching" : "bluetooth"
            glyphColor: Theme.accentInk

            trailing: [
                Label {
                    visible: Bluez.searching
                    text: "Searching"
                    role: "secondary"
                },
                Button {
                    text: "Done"
                    onClicked: root.finish()
                }
            ]
        }

        ItemRow {
            clickable: false
            lines: 2
            title: "Visible to other devices"
            subtitle: "Other devices can find this computer"

            glyph: "eye"

            trailing: Switch {
                name: "Visible"
                checked: Bluez.visible
                onClicked: Bluez.setVisible(!Bluez.visible)
            }
        }

        Divider {
            visible: root.nearbyDevices.length > 0
        }

        // Every row made: the list's height and scroll are exact with the request's box in it
        ListBox {
            id: nearby

            lines: 2
            allMade: true
            visible: root.nearbyDevices.length > 0
            ground: Theme.selection
            values: root.nearbyDevices

            delegate: NearbySlot {}
        }
    }

    // In the pairing device's row's place (NearbySlot)
    readonly property Box nestedRequestBox: Box {
        id: requestBox

        kind: "open"
        temporary: true
        visible: root.requestNested

        head: PairRequest {
            nested: true
            glyph: (root.deviceTypes[root.nearbyDevices[root.requestIndex()]?.icon] ?? ["bluetooth"])[0]
        }

        PairBox {
            id: requestForm
        }
    }
}

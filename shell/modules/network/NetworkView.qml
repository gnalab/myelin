pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

import "PairKinds.js" as PairKinds

// The network panel: the wired row, Wi-Fi and Bluetooth tabs (each only with its
// device), and the tab's WifiList or BluetoothList. A pairing request nobody
// pressed for opens as a PairBox at the end of the panel, so nothing about to be
// clicked moves. The CA file's chooser has the keyboard while open.
PanelView {
    id: root

    // Red when NetworkManager sees limited access or a portal; offline muted
    dockLive: {
        const wifi = Network.activeName !== "";
        const connected = wifi || Network.wiredConnected || Network.online;
        return {
            icon: !wifi && Network.wiredConnected ? "ethernet-port" : connected ? "wifi" : "wifi-off",
            color: Network.limited ? Theme.bad : connected ? Theme.inkDim : Theme.inkMuted
        };
    }

    property string section: "wifi"

    readonly property bool showWifi: Network.wifiDevice !== null
    readonly property bool bluetoothOn: Settings.isOn("bluetooth.enable")
    readonly property bool showBluetooth: bluetoothOn && Bluez.available
    // The tabs there are devices for, and the one shown
    readonly property var tabs: [
        {
            id: "wifi",
            label: "Wi-Fi",
            icon: "wifi",
            shown: showWifi
        },
        {
            id: "bluetooth",
            label: "Bluetooth",
            icon: "bluetooth",
            shown: showBluetooth
        }
    ].filter(t => t.shown)
    readonly property string tab: showBluetooth && (section === "bluetooth" || !showWifi) ? "bluetooth" : showWifi ? "wifi" : ""
    readonly property bool wifiBlocked: !Network.wifiHardwareEnabled
    readonly property bool pairOpen: tab === "bluetooth" && Bluez.requestKind !== ""
    readonly property bool pairAtEnd: pairOpen && !bluetooth.requestNested
    readonly property bool codeOpen: pairOpen && PairKinds.entry.includes(Bluez.requestKind)

    // network.rows rows (a fraction shows part of the next) and their gaps
    readonly property real rowsRoom: {
        const n = Settings.values.network.rows;
        return Math.floor(n * Theme.rowHeightTall + (Math.ceil(n) - 1) * Theme.rowGap);
    }
    readonly property bool rowsFixed: Settings.isOn("network.rowsFixed")

    // Set and called by the gallery's steps
    property alias joinSecurity: wifi.otherSecurity
    property alias joinCa: wifi.rowCa
    property alias joinMessage: wifi.rowMessage
    property alias passwordShown: wifi.rowPasswordShown

    function toggleDetails(name: string): void {
        wifi.toggleDetails(name);
    }

    function openPassword(name: string): void {
        wifi.openPassword(name);
    }

    function openJoin(name: string): void {
        wifi.openJoin(name);
    }

    function focusForm(): void {
        wifi.focusForm();
    }

    function pickEap(eap: string): void {
        wifi.activeForm.pickEap(eap);
    }

    function forget(): void {
        endPair.clear();
        bluetooth.forget();
        wifi.forget();
    }

    function showRequest(): void {
        if (bluetoothOn && Bluez.requestKind !== "")
            section = "bluetooth";
    }

    function showEndPair(): void {
        if (!pairAtEnd)
            return;
        bodyScroll.settle();
        bodyScroll.reveal(pairBox, false);
    }

    function focusCode(): void {
        codeField()?.forceActiveFocus();
    }

    function codeField(): Item {
        return pairAtEnd ? (endPair.codeOpen ? endPair.code : null) : bluetooth.codeField();
    }

    keys: [
        {
            keys: "Tab",
            text: "The next line of a form"
        },
        {
            keys: "Enter",
            text: "Join, or answer a pairing"
        },
        {
            keys: "Esc",
            text: "Cancel the open form, else close"
        }
    ]
    helpQuestion: true
    spacing: Theme.rowGap
    wantsKeyboard: wifi.formOpen || codeOpen
    lendsKeyboard: caPicker.running
    // Opening with a pairing request open shows the request's tab
    onActiveChanged: {
        if (!active) {
            caPicker.stop();
            forget();
        } else {
            hideHelp();
            forceActiveFocus();
            wifi.opened();
            showRequest();
            Qt.callLater(focusCode);
        }
    }
    onCodeOpenChanged: {
        if (codeOpen)
            Qt.callLater(focusCode);
    }
    onPairAtEndChanged: {
        if (pairAtEnd)
            Qt.callLater(showEndPair);
    }
    Component.onCompleted: showRequest()

    Keys.onPressed: event => {
        event.accepted = root.helpKey(event, true);
    }

    header: ColumnLayout {
        Layout.fillWidth: true
        spacing: 0

        ItemRow {
            visible: Network.hasWired
            clickable: false
            title: "Wired"
            subtitle: Network.wiredConnected ? (Network.wiredSpeed > 0 ? "Connected · " + Format.bitrate(Network.wiredSpeed) : "Connected") : Network.wiredLink ? "Disconnected" : "No cable"
            muted: !Network.wiredLink

            lead: Icon {
                name: "ethernet-port"
                color: Network.wiredConnected ? Theme.accentInk : Network.wiredLink ? Theme.inkDim : Theme.inkMuted
            }
        }

        Divider {
            visible: Network.hasWired && root.tab !== ""
        }

        PanelHeader {
            id: head

            readonly property bool wifi: root.tab === "wifi"

            visible: root.tab !== ""

            tabs: Segmented {
                Layout.fillWidth: true
                tabs: true
                size: "form"
                model: root.tabs.map(t => ({
                            label: t.label,
                            icon: t.icon
                        }))
                current: root.tabs.findIndex(t => t.id === root.tab)
                onPicked: index => root.section = root.tabs[index].id
            }

            trailing: Switch {
                name: head.wifi ? "Wi-Fi" : "Bluetooth"
                checked: head.wifi ? Network.wifiEnabled && !root.wifiBlocked : Bluez.enabled
                enabled: head.wifi ? !root.wifiBlocked : !Bluez.blocked
                onClicked: head.wifi ? Network.setWifi(!Network.wifiEnabled) : Bluez.setEnabled(!Bluez.enabled)
            }
        }
    }

    // On close the focus goes back to the island's monitor
    CaPicker {
        id: caPicker

        onRunningChanged: {
            if (!running)
                Focus.island();
        }
    }

    Binding {
        target: Network
        property: "scanWanted"
        value: root.active
    }

    Connections {
        target: Bluez

        // A new request: its tab; an open file chooser ends, so the island shows it
        function onRequestKindChanged(): void {
            if (Bluez.requestKind !== "")
                caPicker.stop();
            root.showRequest();
        }
    }

    WifiList {
        id: wifi

        objectName: "wifi"
        panel: root
        picker: caPicker
        shown: root.tab === "wifi"
        rowsRoom: root.rowsRoom
        rowsFixed: root.rowsFixed
        room: root.bodyRoom
    }

    BluetoothList {
        id: bluetooth

        objectName: "bluetooth"
        panel: root
        shown: root.tab === "bluetooth"
        rowsRoom: root.rowsRoom
        rowsFixed: root.rowsFixed
        room: root.bodyRoom - (root.pairAtEnd ? pairBox.implicitHeight + root.spacing : 0)
    }

    Box {
        id: pairBox

        kind: "open"
        visible: root.pairAtEnd

        PairBox {
            id: endPair
        }
    }
}

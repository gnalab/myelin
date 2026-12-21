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

// Network: radios only (other connections are modules with their own
// panels). Its header: the wired device's row while there is one (dimmed
// without a cable) and a Divider, then a PanelHeader with Wi-Fi and
// Bluetooth as tabs across it and the shown radio's switch at its end
// (dimmed while the radio is blocked). A tab shows only with its device: no
// Bluetooth adapter (or bluetooth.enable off), no Bluetooth tab; no Wi-Fi
// device, no Wi-Fi tab. The body is the tab's: WifiList (the networks,
// "Other network", the boxes that open in place) or BluetoothList (the
// paired devices, "Pair new device" and its box). Each tab's list shows
// `network.rows` rows, then scrolls (3.5: the fourth row cut, a hint that
// there is more); every row in both lists is two lines high, so two rows
// make the same panel in either tab. With fewer rows, none or the radio off
// the list keeps that height (`network.rowsFixed`). No footer: the panel
// ends with its action row. Past the panel's maximum the lists unfold into
// the body, the one scroll, and the header stays (design "General rules" L).
//
// A Bluetooth pairing request nobody pressed for opens the Bluetooth tab
// and comes in at the end of the panel, an open box (PairBox: who asks and
// the code as its second line, or a Code field, and the answers), so
// nothing one might be about to click moves; one for a device of the Pair
// new device box opens at its row there.
//
// Closing the panel closes the open box and forgets what was typed (the
// Code field's too), the lists back at the top; a join already running
// keeps its form until it ends. The CA file's chooser (CaPicker) ends
// whenever the panel stops showing, and when a pairing request comes; while
// it is open the panel lends it the keyboard (lendsKeyboard: the island
// steps aside).
PanelView {
    id: root

    // The dock's icon: Wi-Fi arcs while on Wi-Fi, a port on wired only,
    // struck-out arcs offline (muted, not red); red when NetworkManager sees
    // limited access or a portal
    dockLive: {
        const wifi = Network.activeName !== "";
        const connected = wifi || Network.wiredConnected || Network.online;
        return {
            path: !wifi && Network.wiredConnected ? Icons.ethernetPort : connected ? Icons.wifi : Icons.wifiOff,
            color: Network.limited ? Theme.bad : connected ? Theme.inkDim : Theme.inkMuted
        };
    }

    // The tab picked: "wifi" or "bluetooth"
    property string section: "wifi"

    readonly property bool showWifi: Network.wifiDevice !== null
    // The Bluetooth part (its tab and the pairing request) shows while
    // bluetooth.enable; its tab needs an adapter
    readonly property bool bluetoothOn: Settings.isOn("bluetooth.enable")
    readonly property bool showBluetooth: bluetoothOn && Bluez.available
    // The tabs there are devices for, and the one shown: the picked one,
    // else the only one
    readonly property var tabs: [
        {
            id: "wifi",
            label: "Wi-Fi",
            icon: Icons.wifi,
            shown: showWifi
        },
        {
            id: "bluetooth",
            label: "Bluetooth",
            icon: Icons.bluetooth,
            shown: showBluetooth
        }
    ].filter(t => t.shown)
    readonly property string tab: showBluetooth && (section === "bluetooth" || !showWifi) ? "bluetooth" : showWifi ? "wifi" : ""
    readonly property bool wifiBlocked: !Network.wifiHardwareEnabled
    // The pairing request shows (on the Bluetooth tab): at the end of the
    // panel, or at its device's row in the Pair new device box
    readonly property bool pairOpen: tab === "bluetooth" && Bluez.requestKind !== ""
    readonly property bool pairAtEnd: pairOpen && !bluetooth.requestNested
    // The pairing request asks for a code to type here
    readonly property bool codeOpen: pairOpen && PairKinds.entry.includes(Bluez.requestKind)

    // The height of network.rows rows (a fraction: part of the next one)
    // and the gaps between them; every row is rowHeightTall high
    readonly property real rowsRoom: {
        const n = Settings.values.network.rows;
        return Math.floor(n * Theme.rowHeightTall + (Math.ceil(n) - 1) * Theme.rowGap);
    }
    // The lists keep rowsRoom with fewer rows (network.rowsFixed), else
    // shrink to their rows
    readonly property bool rowsFixed: Settings.isOn("network.rowsFixed")

    // For the gallery's steps (they set and call the view): the hidden
    // network's security, the open row's CA choice, failure and eye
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

    // The panel closed: the Code fields empty, the lists back at the top,
    // the open box closes (a join that runs keeps its form until it ends)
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

    // The Code field of the request that shows, else null
    function codeField(): Item {
        return pairAtEnd ? (endPair.codeOpen ? endPair.code : null) : bluetooth.codeField();
    }

    // The keys the panel has (forms: Tab moves between the lines)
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
    // The chooser has the keyboard while it is open (the island steps aside)
    lendsKeyboard: caPicker.running
    // Closing the panel forgets what was typed (forget()). Opening it with a
    // pairing request open (a click on its peek, a code to type) shows the
    // request's tab
    onActiveChanged: {
        // The panel gone: the chooser goes with it, whatever else stays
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
    // The Code field shown (a new request, its tab picked again) gets the
    // keyboard's focus
    onCodeOpenChanged: {
        if (codeOpen)
            Qt.callLater(focusCode);
    }
    // A request at the end of the panel shows whole (past the maximum the
    // body scrolls to it)
    onPairAtEndChanged: {
        if (pairAtEnd)
            Qt.callLater(showEndPair);
    }
    Component.onCompleted: showRequest()

    Keys.onPressed: event => {
        event.accepted = root.helpKey(event, true);
    }

    // The wired device's row and a Divider, then the tabs with the shown
    // radio's switch
    header: ColumnLayout {
        Layout.fillWidth: true
        spacing: 0

        // Read-only: nothing happens on a click
        ItemRow {
            visible: Network.hasWired
            clickable: false
            title: "Wired"
            subtitle: Network.wiredConnected ? (Network.wiredSpeed > 0 ? "Connected · " + Format.bitrate(Network.wiredSpeed) : "Connected") : Network.wiredLink ? "Disconnected" : "No cable"
            muted: !Network.wiredLink

            lead: Icon {
                path: Icons.ethernetPort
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

            // Dimmed while the radio is blocked
            trailing: Switch {
                name: head.wifi ? "Wi-Fi" : "Bluetooth"
                checked: head.wifi ? Network.wifiEnabled && !root.wifiBlocked : Bluez.enabled
                enabled: head.wifi ? !root.wifiBlocked : !Bluez.blocked
                onToggled: head.wifi ? Network.setWifi(!Network.wifiEnabled) : Bluez.setEnabled(!Bluez.enabled)
            }
        }
    }

    // The CA file's chooser: the file picked goes into the open form's
    // field (WifiList); when it closes, the focus back on the island's
    // monitor
    CaPicker {
        id: caPicker

        onRunningChanged: {
            if (!running)
                Focus.island();
        }
    }

    // Scan while the panel is open, whichever tab or form shows
    Binding {
        target: Network
        property: "scanWanted"
        value: root.active
    }

    Connections {
        target: Bluez

        // A new request: its tab; an open file chooser ends, so the island
        // shows the request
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

    // A pairing request nobody pressed for, at the end of the panel
    Box {
        id: pairBox

        kind: "open"
        visible: root.pairAtEnd

        PairBox {
            id: endPair
        }
    }
}

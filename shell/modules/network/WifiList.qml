pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// The Wi-Fi tab's body: the networks in `rowsRoom`, then "Other network". One
// box opens at a time where it was pressed (a row's details or JoinForm, or the
// hidden network's join under the list). The box lives outside the rows, so a
// scan that re-sorts or drops its network keeps what is typed.
ColumnLayout {
    id: root

    // Its body is the one scroll past the panel's maximum
    required property PanelView panel
    property CaPicker picker: null
    property bool shown: false
    property real rowsRoom: 0
    property bool rowsFixed: true
    // The most this part may take of the panel's body
    property real room: Infinity

    // The open row's network name; "" for none
    property string openFor: ""
    // "" (details), "password", "enterprise" or "other" (the last two join through nmcli)
    property string form: ""
    // Keeps the open row while a scan has dropped its network
    property var openSnapshot: null
    // Set by the gallery's steps
    property alias otherSecurity: otherForm.security
    property alias rowCa: rowForm.ca
    property alias rowMessage: rowForm.message
    property alias rowPasswordShown: rowForm.passwordShown

    readonly property bool wifiBlocked: !Network.wifiHardwareEnabled
    readonly property bool listOpen: shown && Network.wifiEnabled && !wifiBlocked
    readonly property bool boxOpen: listOpen && (openFor !== "" || form === "other")
    readonly property bool rowBoxOpen: boxOpen && form !== "other" && openIndex >= 0
    readonly property bool otherOpen: boxOpen && form === "other"
    readonly property bool formOpen: boxOpen && form !== ""
    readonly property bool needsNmcli: form === "enterprise" || form === "other"
    readonly property JoinForm activeForm: form === "other" ? otherForm : rowForm
    readonly property var scannedNetwork: openFor === "" ? null : Network.networkByName(openFor)
    readonly property var openNetwork: scannedNetwork ?? openSnapshot

    // Rows keep their places while the pointer is on the list or a row is open
    property bool pointerOn: false
    property var heldOrder: []
    readonly property bool orderHeld: pointerOn || openFor !== ""
    readonly property var shownNetworks: {
        const list = Network.networks;
        if (!orderHeld)
            return list;
        const dropped = openFor !== "" && openSnapshot !== null && !list.some(n => n.name === openFor);
        return heldSort(dropped ? list.concat([openSnapshot]) : list);
    }
    readonly property int openIndex: openFor === "" ? -1 : shownNetworks.findIndex(n => n.name === openFor)
    readonly property bool listShown: listOpen && shownNetworks.length > 0

    // network.rows rows, grown by an open box's lines
    readonly property real listRoom: rowsRoom + (rowBoxOpen ? rowBox.implicitHeight - Theme.rowHeightTall : 0)
    readonly property real foldedHeight: rowsFixed ? listRoom : Math.min(list.contentHeight, listRoom)
    readonly property real restHeight: (emptyWanted ? (rowsFixed ? empty.Layout.preferredHeight : empty.implicitHeight) + spacing : 0) + (otherRowWanted ? otherRow.implicitHeight + spacing : 0) + (otherOpen ? otherBox.implicitHeight + spacing : 0)
    // Past the panel's maximum: the list as tall as its rows, the body scrolls
    readonly property bool unfolded: listShown && foldedHeight + restHeight > room + 0.5
    readonly property bool emptyWanted: shown && (!listOpen || shownNetworks.length === 0 && !boxOpen)
    readonly property bool otherRowWanted: listOpen && form !== "other"

    function hold(): void {
        if (!orderHeld)
            heldOrder = shownNetworks.map(n => n.name);
    }

    function holdOrder(held: bool): void {
        if (held)
            hold();
        pointerOn = held;
    }

    function heldSort(list: var): var {
        const place = n => {
            const i = heldOrder.indexOf(n.name);
            return i < 0 ? heldOrder.length : i;
        };
        return list.map((n, i) => ({
                    n: n,
                    i: i
                })).sort((a, b) => place(a.n) - place(b.n) || a.i - b.i).map(e => e.n);
    }

    // Network.signalBars (1..4) as a Lucide icon name
    function barsIcon(count: int): string {
        return ["wifi-zero", "wifi-low", "wifi-high", "wifi"][Math.max(1, Math.min(4, count)) - 1];
    }

    function openSubtitle(n: var): string {
        const state = Network.stateText(n);
        if (state !== "")
            return state;
        return Network.securityText(n) + (Network.enterprise(n) && Network.nmcliAvailable ? " · Enterprise" : "");
    }

    // Opens a box ("" with "other": the hidden network's); another box's attempt ends
    function openRow(name: string, kind: string): void {
        if (openFor !== "" && openFor !== name || form !== kind)
            endAttempt();
        // Another network: the last result goes (its own refused key stays for retyping)
        if (Network.failedName !== name)
            Network.clearResult();
        rowForm.reset();
        otherForm.reset();
        hold();
        const n = Network.networkByName(name);
        openSnapshot = n ? {
            name: n.name,
            signalStrength: n.signalStrength,
            security: n.security,
            known: n.known,
            connected: false,
            stateChanging: false
        } : null;
        openFor = name;
        form = kind;
        Qt.callLater(focusForm);
        showOpen(true);
    }

    // Its form's Cancel without closing
    function endAttempt(): void {
        if (form !== "" && activeForm.busy) {
            if (needsNmcli)
                Network.cancelJoin();
            else if (openNetwork !== null)
                Network.cancel(openNetwork);
        }
    }

    // Cancel, Esc, a second click on the details (a running nmcli join is cancelled)
    function closeRow(): void {
        if (needsNmcli)
            Network.cancelJoin();
        rowForm.reset();
        otherForm.reset();
        openFor = "";
        form = "";
        openSnapshot = null;
        if (!panel.bodyScroll.scrolls)
            panel.bodyScroll.contentY = 0;
    }

    function dropBox(): void {
        closeRow();
        list.contentY = 0;
    }

    function locked(): bool {
        return form !== "" && activeForm.busy;
    }

    function toggleDetails(name: string): void {
        if (openFor === name && form === "") {
            closeRow();
        } else {
            openRow(name, "");
            Network.readDetails();
        }
    }

    function activate(n: var): void {
        if (Network.busyWith(n) || n.connected || !Network.supported(n))
            return;
        if (Network.joinable(n)) {
            openJoin(n.name);
        } else if (Network.asksPassword(n)) {
            openPassword(n.name);
        } else {
            if (openFor !== "" || form !== "")
                closeRow();
            Network.connect(n);
        }
    }

    function openPassword(name: string): void {
        openRow(name, "password");
    }

    // name: a scanned 802.1X network, or "" for "Other network"
    function openJoin(name: string): void {
        openRow(name, name === "" ? "other" : "enterprise");
    }

    function focusForm(): void {
        if (formOpen)
            activeForm.focusFirst();
    }

    // The asks of one event loop pass make one scroll (scrollOpen), after layout
    property bool boxAsked: false

    function showOpen(withBox: bool): void {
        boxAsked = boxAsked || withBox;
        Qt.callLater(scrollOpen);
    }

    // The box from its head, then the focused field's line, in whichever view scrolls
    function scrollOpen(): void {
        const withBox = boxAsked;
        boxAsked = false;
        if (!boxOpen)
            return;
        panel.bodyScroll.settle();
        list.settle();
        const inList = rowBoxOpen && !unfolded;
        const scroller = inList ? list : panel.bodyScroll;
        const box = otherOpen ? otherHead : rowBox;
        if (withBox)
            scroller.reveal(box, false);
        const line = activeForm.focusedLine();
        if (line)
            scroller.reveal(line, false);
    }

    // With the panel closed: a low notification, and the box closes
    function failed(name: string, why: string): void {
        if (panel.active) {
            focusForm();
            return;
        }
        Bus.notify({
            appName: "Network",
            icon: "network-wireless",
            summary: `Couldn't join ${name}`,
            body: why,
            urgency: NotificationUrgency.Low
        });
        dropBox();
    }

    function joinFinished(ok: bool): void {
        if (!needsNmcli)
            return;
        if (ok) {
            closeRow();
            return;
        }
        activeForm.message = Network.joinError;
        if (activeForm.message !== "")
            failed(activeForm.options.ssid, activeForm.message);
    }

    // The panel closed: the box closes unless its form connects
    function forget(): void {
        if (!locked())
            dropBox();
    }

    function opened(): void {
        if (openFor === "" && form === "")
            list.contentY = 0;
        Qt.callLater(focusForm);
    }

    Layout.fillWidth: true
    visible: shown
    spacing: Theme.rowGap

    onFormOpenChanged: {
        if (formOpen)
            Qt.callLater(focusForm);
    }
    onUnfoldedChanged: showOpen(false)

    Connections {
        target: root.picker

        function onPicked(path: string): void {
            if (root.formOpen)
                root.activeForm.picked(path);
        }
    }

    Connections {
        target: Network

        // An nmcli form closes on joinFinished instead: NetworkManager reports it
        // connected before the join's last step, and closeRow() would cancel the join
        function onActiveNameChanged(): void {
            if (root.openFor === "" || root.form === "enterprise")
                return;
            if (root.form === "" ? Network.activeName !== root.openFor : Network.activeName === root.openFor)
                root.closeRow();
        }

        function onFailedNameChanged(): void {
            if (Network.failedName !== "" && Network.failedName === root.openFor && root.form === "password")
                root.failed(root.openFor, Network.stateText(root.openNetwork));
        }

        function onJoinFinished(ok: bool): void {
            root.joinFinished(ok);
        }
    }

    // Drawn only while in the list's view, icons only while its middle is: the
    // software renderer draws Shapes past the list's clip. Keeps its height.
    component InView: Item {
        id: slot

        readonly property Flickable flick: list.flick
        readonly property bool inView: root.unfolded || y + height > flick.contentY && y < flick.contentY + flick.height
        readonly property bool middleIn: root.unfolded || y + height / 2 >= flick.contentY && y + height / 2 < flick.contentY + flick.height

        Layout.fillWidth: true
        implicitHeight: item.implicitHeight

        property alias item: net
        required property var modelData

        WifiItem {
            id: net

            width: parent.width
            modelData: slot.modelData
            visible: slot.inView
            iconsShown: slot.middleIn
        }
    }

    component WifiItem: ItemRow {
        id: net

        property var modelData
        property bool head: false
        property bool iconsShown: true
        readonly property bool busy: Network.busyWith(modelData)

        // Two lines high even with one: every row of the lists is one height
        implicitHeight: Theme.rowHeightTall
        enabled: Network.supported(modelData)
        selected: !head && modelData.connected && root.openFor === ""
        title: modelData.name
        subtitle: root.openSubtitle(modelData)
        subtitleColor: Network.failed(modelData) ? Theme.bad : Theme.inkMuted
        // A click on the open row closes its details; a form closes with Cancel or Esc
        onClicked: {
            if (head) {
                if (root.form === "")
                    root.closeRow();
            } else if (modelData.connected) {
                root.toggleDetails(modelData.name);
            } else {
                root.activate(modelData);
            }
        }

        // Live strength over the unlit arcs (Lucide's partial Wi-Fi icons lie on the full one)
        lead: Item {
            implicitWidth: Theme.iconSize
            implicitHeight: Theme.iconSize
            // opacity, not visible: the row keeps its shape
            opacity: net.iconsShown ? 1 : 0

            Icon {
                name: "wifi"
                color: Theme.dotIdle
            }

            Icon {
                name: root.barsIcon(Network.signalBars(net.modelData))
                color: net.modelData.connected ? Theme.accentInk : Theme.ink
            }
        }

        tag: Icon {
            visible: Network.secured(net.modelData)
            opacity: net.iconsShown ? 1 : 0
            implicitWidth: Theme.smallFontSize
            implicitHeight: Theme.smallFontSize
            name: "lock"
            color: Theme.inkMuted
        }

        trailing: Button {
            visible: net.busy && !net.head
            text: "Cancel"
            onClicked: Network.cancel(net.modelData)
        }

        actions: [
            Button {
                visible: net.modelData.known && !net.modelData.connected && !net.busy && !net.head
                text: "Forget"
                onClicked: Network.forget(net.modelData)
            },
            Button {
                visible: !net.modelData.connected && !net.busy && !net.head
                text: "Connect"
                onClicked: root.activate(net.modelData)
            }
        ]
    }

    EmptyState {
        id: empty

        Layout.preferredHeight: root.rowsFixed ? root.rowsRoom + (root.otherRowWanted ? 0 : root.spacing + otherRow.implicitHeight) : -1
        visible: root.emptyWanted
        text: root.wifiBlocked ? "Wi-Fi is blocked" : !Network.wifiEnabled ? "Wi-Fi is off" : "Scanning"
        reason: root.wifiBlocked ? "A hardware switch or rfkill turned it off" : ""
    }

    // The rows up to the open one, its box, the rest; every row made (a short list)
    ScrollBox {
        id: list

        Layout.preferredHeight: root.unfolded ? contentHeight : root.foldedHeight
        visible: root.listShown
        room: root.unfolded ? Infinity : root.listRoom
        spacing: Theme.rowGap
        onHeightChanged: root.showOpen(false)

        // On the rows' column, so the rows' own hover still works
        HoverHandler {
            onHoveredChanged: root.holdOrder(hovered)
        }

        Repeater {
            model: ScriptModel {
                values: root.shownNetworks.slice(0, root.rowBoxOpen ? root.openIndex : root.shownNetworks.length)
            }

            delegate: InView {}
        }

        Box {
            id: rowBox

            kind: "open"
            visible: root.rowBoxOpen
            onImplicitHeightChanged: root.showOpen(true)

            WifiItem {
                Layout.fillWidth: true
                head: true
                modelData: root.openNetwork ?? {
                    name: "",
                    signalStrength: 0,
                    security: 0,
                    known: false,
                    connected: false,
                    stateChanging: false
                }
            }

            JoinForm {
                id: rowForm

                Layout.bottomMargin: Theme.gapSmall
                visible: root.rowBoxOpen
                kind: root.form === "other" ? "" : root.form
                ssid: root.openFor
                scanned: root.scannedNetwork
                network: root.openNetwork
                picker: root.picker
                onClosed: root.closeRow()
                onRevealAsked: root.showOpen(false)
            }
        }

        Repeater {
            model: ScriptModel {
                values: root.rowBoxOpen ? root.shownNetworks.slice(root.openIndex + 1) : []
            }

            delegate: InView {}
        }
    }

    ItemRow {
        id: otherRow

        visible: root.otherRowWanted
        action: true
        title: "Other network"
        onClicked: root.openJoin("")
    }

    Box {
        id: otherBox

        kind: "open"
        visible: root.otherOpen
        onImplicitHeightChanged: root.showOpen(false)

        ItemRow {
            id: otherHead

            action: true
            title: "Other network"
            clickable: false
        }

        JoinForm {
            id: otherForm

            Layout.bottomMargin: Theme.gapSmall
            visible: root.otherOpen
            kind: "other"
            picker: root.picker
            onClosed: root.closeRow()
            onRevealAsked: root.showOpen(false)
        }
    }
}

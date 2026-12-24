pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications

import qs.ui.controls
import qs.island
import qs.ui.patterns
import qs.services.bus
import qs.theme

// Wi-Fi tab body: the networks (a ListBox), then "Other network". One box opens at a time where it was
// pressed (a row's details or JoinForm in its row's place in the list, or the hidden network's join under
// it). The row's box is one item of this list's, shown in the open row's delegate, so a scan that re-sorts or
// drops its network, or its delegate going, keeps what is typed. A Section without a title: its rows rowGap
// apart.
Section {
    id: root

    // Its body scrolls past the panel's maximum
    required property PanelView panel
    property CaPicker picker: null
    property bool shown: false

    property string openFor: ""
    // "" (details), "password", "enterprise" or "other" (the last two join through nmcli)
    property string form: ""
    // Keeps the open row while a scan has dropped its network
    property var openSnapshot: null
    readonly property var noNetwork: ({
            name: "",
            signalStrength: 0,
            security: 0,
            known: false,
            connected: false,
            stateChanging: false
        })
    // For the gallery's steps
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
    // Kept while a box is open: what is above the box stays put
    readonly property bool emptyWanted: shown && (!listOpen || shownNetworks.length === 0)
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
    function openBox(name: string, kind: string): void {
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

    // The form's Cancel, without closing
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
        list.positionViewAtBeginning();
    }

    function locked(): bool {
        return form !== "" && activeForm.busy;
    }

    function toggleDetails(name: string): void {
        if (openFor === name && form === "") {
            closeRow();
        } else {
            openBox(name, "");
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
        openBox(name, "password");
    }

    // name: a scanned 802.1X network, or "" for "Other network"
    function openJoin(name: string): void {
        openBox(name, name === "" ? "other" : "enterprise");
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

    // The box's head, then the focused field's line, into view (a row's box: the list's view, and the
    // body's while that scrolls too; Other network's: the body's); the rows above stay put
    function scrollOpen(): void {
        const withBox = boxAsked;
        boxAsked = false;
        if (!boxOpen)
            return;
        // Asked for the box: its row's delegate made, so the box shows in it. The list laid out first, then
        // the body it grows.
        list.forceLayout();
        if (withBox && rowBoxOpen && list.itemAtIndex(openIndex) === null)
            list.positionViewAtIndex(openIndex, ListView.Visible);
        panel.bodyScroll.settle();
        const head = otherOpen ? otherHead : rowHead;
        const line = activeForm.focusedLine();
        for (const target of [withBox ? head : null, line]) {
            if (target === null)
                continue;
            if (rowBoxOpen)
                list.revealItem(target);
            else
                panel.bodyScroll.reveal(target, false);
        }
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
            list.positionViewAtBeginning();
        Qt.callLater(focusForm);
    }

    visible: shown

    onFormOpenChanged: {
        if (formOpen)
            Qt.callLater(focusForm);
    }

    // The body starts scrolling: the focused line in its view
    Connections {
        target: root.panel.bodyScroll

        function onScrollsChanged(): void {
            root.showOpen(false);
        }
    }

    Connections {
        target: root.picker

        function onPicked(path: string): void {
            if (root.formOpen)
                root.activeForm.picked(path);
        }
    }

    Connections {
        target: Network

        // An nmcli form closes on joinFinished instead: NetworkManager reports connected before the
        // join's last step, and closeRow() would cancel the join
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

    // A network's row; at openIndex the open row's box in its place, as tall as the box. The box stays this
    // list's: the delegate going (its network dropped, or past the cache buffer) leaves the box and what is
    // typed, without a parent until a delegate at openIndex takes it again.
    component WifiSlot: Item {
        id: slot

        required property var modelData
        required property int index
        readonly property bool opens: root.rowBoxOpen && index === root.openIndex
        readonly property Item shown: opens ? rowBox : row

        // Closed, the box leaves the row: the list reveals it no more
        onOpensChanged: {
            if (!opens && rowBox.parent === slot)
                rowBox.parent = null;
        }

        implicitWidth: ListView.view.width
        implicitHeight: shown.implicitHeight

        WifiItem {
            id: row

            width: parent.width
            visible: !slot.opens
            modelData: slot.modelData
        }

        Binding {
            when: slot.opens
            target: rowBox
            property: "parent"
            value: slot
            restoreMode: Binding.RestoreNone
        }

        Binding {
            when: slot.opens
            target: rowBox
            property: "width"
            value: slot.width
            restoreMode: Binding.RestoreNone
        }
    }

    component WifiItem: ItemRow {
        id: net

        property var modelData
        // A vanished network is deleted before its row goes (a var property isn't told): read a blank one
        // meanwhile, on every read
        function nw(): var {
            return modelData ?? root.noNetwork;
        }
        readonly property bool busy: Network.busyWith(nw())

        enabled: Network.supported(nw())
        selected: nw().connected && root.openFor === ""
        title: nw().name
        subtitle: root.openSubtitle(nw())
        subtitleColor: Network.failed(nw()) ? Theme.bad : Theme.inkMuted
        // A click on the open row closes its details; a form closes with Cancel or Esc
        onClicked: {
            if (boxHead) {
                if (root.form === "")
                    root.closeRow();
            } else if (nw().connected) {
                root.toggleDetails(nw().name);
            } else {
                root.activate(nw());
            }
        }

        // Live strength over the unlit arcs (Lucide's partial Wi-Fi icons lie on the full one)
        glyphBase: "wifi"
        glyph: root.barsIcon(Network.signalBars(net.nw()))
        glyphColor: net.nw().connected ? Theme.accentInk : Theme.ink

        tagGlyph: Network.secured(net.nw()) ? "lock" : ""

        trailing: Button {
            visible: net.busy && !net.boxHead
            text: "Cancel"
            onClicked: Network.cancel(net.nw())
        }

        actions: [
            Button {
                visible: net.nw().known && !net.nw().connected && !net.busy && !net.boxHead
                text: "Forget"
                onClicked: Network.forget(net.nw())
            },
            Button {
                visible: !net.nw().connected && !net.busy && !net.boxHead
                text: "Connect"
                onClicked: root.activate(net.nw())
            }
        ]
    }

    EmptyState {
        id: empty

        standsFor: list
        visible: root.emptyWanted
        text: root.wifiBlocked ? "Wi-Fi is blocked" : !Network.wifiEnabled ? "Wi-Fi is off" : "Scanning"
        reason: root.wifiBlocked ? "A hardware switch or rfkill turned it off" : ""
    }

    // Every row made: the list's height and scroll are exact with the open row's box in it
    ListBox {
        id: list

        lines: 2
        allMade: true
        visible: root.listShown
        values: root.shownNetworks
        onHeightChanged: root.showOpen(false)

        delegate: WifiSlot {}

        // In the list, so the rows' own hover still works
        HoverHandler {
            onHoveredChanged: root.holdOrder(hovered)
        }
    }

    ItemRow {
        id: otherRow

        visible: root.otherRowWanted
        action: true
        title: "Other network"
        onClicked: root.openJoin("")
    }

    // In the Other network row's place
    Box {
        id: otherBox

        kind: "open"
        temporary: true
        standsFor: otherRow
        visible: root.otherOpen
        onImplicitHeightChanged: root.showOpen(false)

        head: ItemRow {
            id: otherHead

            action: true
            title: "Other network"
            clickable: false
        }

        JoinForm {
            id: otherForm

            visible: root.otherOpen
            kind: "other"
            picker: root.picker
            onClosed: root.closeRow()
            onRevealAsked: root.showOpen(false)
        }
    }

    // In the open row's place (WifiSlot)
    readonly property Box openRowBox: Box {
        id: rowBox

        kind: "open"
        temporary: true
        visible: root.rowBoxOpen
        onImplicitHeightChanged: root.showOpen(true)

        head: WifiItem {
            id: rowHead

            // The list's kind also while no delegate holds the box, so its height stays
            lines: list.lines
            modelData: root.openNetwork ?? root.noNetwork
        }

        JoinForm {
            id: rowForm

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
}

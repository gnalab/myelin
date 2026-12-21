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

// The Wi-Fi tab's body: the networks in a list of `rowsRoom` (network.rows
// two-line rows, the last one cut: a hint that there is more), then the
// action row "Other network". With fewer rows, none or the radio off the
// list keeps that room (`rowsFixed`), so what is under it never moves. Off,
// blocked or nothing found yet: an EmptyState in the list's room (the radio
// off: no Other network).
//
// One box at a time opens where it was pressed (design "General rules" J):
// a row opens its box at the row (the row its head, the box's lines under
// it: the connected network's details, a new network's key or its 802.1X
// join; JoinForm), the rows under it move down and the list's room grows by
// the box; "Other network" becomes the head of its box under the list (the
// hidden network's join), the list keeping its room. Past the panel's
// maximum the list's room unfolds into the panel's body, which scrolls to
// show the box from its head (General rules L). The box is outside the
// rows, so a scan that re-sorts the list or drops its network keeps what is
// typed; the rows keep their order while a box is open or the pointer is on
// the list (a re-sort waits until both are gone), and a dropped network's
// row stays while its box is open. A form keeps its values while Wi-Fi is
// off.
//
// One attempt at a time (General rules K): picking another network ends the
// attempt on the open one and clears its result (Network); a busy row
// offers Cancel without the pointer (Connect J). Closing the panel closes
// the box and forgets what was typed, the list back at the top; a join
// already running keeps its form until it ends, a failure meanwhile comes
// back as a low notification.
ColumnLayout {
    id: root

    // The panel: its body (the one scroll at the maximum) and whether it is
    // open
    required property PanelView panel
    // The CA file's chooser (the view's)
    property CaPicker picker: null
    // The Wi-Fi tab shows
    property bool shown: false
    // The list's room for network.rows rows, and whether it stays with fewer
    property real rowsRoom: 0
    property bool rowsFixed: true
    // The most this part may take of the panel's body
    property real room: Infinity

    // The open row (a network's name); "" for none
    property string openFor: ""
    // What opened: "" (the connected network's details), "password" (a new
    // network's key, joined through Quickshell), "enterprise" (a new 802.1X
    // network) or "other" (a hidden network, under the list); the last two
    // join through nmcli
    property string form: ""
    // The open network as it was when it opened: its row stays while a scan
    // has dropped it
    property var openSnapshot: null
    // The forms' values the gallery's steps set (the view's aliases)
    property alias otherSecurity: otherForm.security
    property alias rowCa: rowForm.ca
    property alias rowMessage: rowForm.message
    property alias rowPasswordShown: rowForm.passwordShown

    readonly property bool wifiBlocked: !Network.wifiHardwareEnabled
    readonly property bool listOpen: shown && Network.wifiEnabled && !wifiBlocked
    // A box shows while the list does; its values stay meanwhile
    readonly property bool boxOpen: listOpen && (openFor !== "" || form === "other")
    readonly property bool rowBoxOpen: boxOpen && form !== "other" && openIndex >= 0
    readonly property bool otherOpen: boxOpen && form === "other"
    readonly property bool formOpen: boxOpen && form !== ""
    readonly property bool needsNmcli: form === "enterprise" || form === "other"
    // The form of the box (the row's, or Other network's)
    readonly property JoinForm activeForm: form === "other" ? otherForm : rowForm
    // The open network as scanned (null while a scan has dropped it), and
    // the scanned one, else as it was
    readonly property var scannedNetwork: openFor === "" ? null : Network.networkByName(openFor)
    readonly property var openNetwork: scannedNetwork ?? openSnapshot

    // The rows keep the places they had while the pointer is on the list or
    // a row is open (new ones go last); the list re-sorts once both are gone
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
    // The open row's place: its box stands there in the list
    readonly property int openIndex: openFor === "" ? -1 : shownNetworks.findIndex(n => n.name === openFor)
    readonly property bool listShown: listOpen && shownNetworks.length > 0

    // The list's room: network.rows rows, grown by an open box's lines (its
    // head is a row of the list)
    readonly property real listRoom: rowsRoom + (rowBoxOpen ? rowBox.implicitHeight - Theme.rowHeightTall : 0)
    // Its height folded: the room (fixed), else its rows up to the room
    readonly property real foldedHeight: rowsFixed ? listRoom : Math.min(list.contentHeight, listRoom)
    // The rest of this part: the empty state, Other network's row or box
    readonly property real restHeight: (emptyWanted ? (rowsFixed ? empty.Layout.preferredHeight : empty.implicitHeight) + spacing : 0) + (otherRowWanted ? otherRow.implicitHeight + spacing : 0) + (otherOpen ? otherBox.implicitHeight + spacing : 0)
    // Past the panel's maximum: the list as tall as its rows, the panel's
    // body the one scroll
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

    // Network.signalBars (1..4) as Wi-Fi arcs: the dot alone, then one, two,
    // three arcs
    function barsPath(count: int): string {
        return [Icons.wifiZero, Icons.wifiLow, Icons.wifiHigh, Icons.wifi][Math.max(1, Math.min(4, count)) - 1];
    }

    // A row's second line: progress, a failure or its state (Connected,
    // Saved), else its security
    function openSubtitle(n: var): string {
        const state = Network.stateText(n);
        if (state !== "")
            return state;
        return Network.securityText(n) + (Network.enterprise(n) && Network.nmcliAvailable ? " · Enterprise" : "");
    }

    // Opens a box (name "" with kind "other": the hidden network's form);
    // what was typed in another one is dropped, the attempt on another
    // network ends and its result clears (one attempt at a time)
    function openRow(name: string, kind: string): void {
        if (openFor !== "" && openFor !== name || form !== kind)
            endAttempt();
        // Another network: the last one's result goes (its own refused key
        // stays while it opens again for retyping)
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

    // The open box's attempt ends (its form's Cancel without closing)
    function endAttempt(): void {
        if (form !== "" && activeForm.busy) {
            if (needsNmcli)
                Network.cancelJoin();
            else if (openNetwork !== null)
                Network.cancel(openNetwork);
        }
    }

    // Cancel, Esc, a second click on the details: the box closes (a running
    // nmcli join is cancelled, its profile deleted) and the keyboard goes
    // back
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

    // Closes the open box and forgets what was typed, the list back at the
    // top
    function dropBox(): void {
        closeRow();
        list.contentY = 0;
    }

    // A form that is connecting keeps its box when the panel closes
    function locked(): bool {
        return form !== "" && activeForm.busy;
    }

    // The connected network's details open and close with a click on it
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

    // Asks for the open box (withBox: a box opened, or its height changed),
    // then the focused field, to show. The asks of one pass of the event
    // loop make one scroll (scrollOpen), with the sizes the layout settles
    // on.
    property bool boxAsked: false

    function showOpen(withBox: bool): void {
        boxAsked = boxAsked || withBox;
        Qt.callLater(scrollOpen);
    }

    // The box from its head (if it fits whole, as little as that takes),
    // then the focused field's line: in the list's own scroll, or in the
    // panel's body while the list is unfolded or the box is under the list
    function scrollOpen(): void {
        const withBox = boxAsked;
        boxAsked = false;
        if (!boxOpen)
            return;
        panel.bodyScroll.settle();
        list.settle();
        const inList = rowBoxOpen && !unfolded;
        const scroller = inList ? list : panel.bodyScroll;
        const box = otherOpen ? otherBox : rowBox;
        if (withBox)
            scroller.reveal(box, false);
        const line = activeForm.focusedLine();
        if (line)
            scroller.reveal(line, false);
    }

    // A join from the open form failed: the field selected, or with the
    // panel closed a low notification (Bus.notify: none without a
    // notifications provider) and the box closes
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

    // The panel closed: the open box closes unless its form connects
    function forget(): void {
        if (!locked())
            dropBox();
    }

    // The panel opened: a join that ran on while it was closed has ended
    // (its box closed): the list starts at the top too
    function opened(): void {
        if (openFor === "" && form === "")
            list.contentY = 0;
        Qt.callLater(focusForm);
    }

    Layout.fillWidth: true
    visible: shown
    spacing: Theme.rowGap

    // A form shown again (Wi-Fi back on, its tab picked again) gets the
    // keyboard's focus back
    onFormOpenChanged: {
        if (formOpen)
            Qt.callLater(focusForm);
    }
    onUnfoldedChanged: showOpen(true)

    Connections {
        target: root.picker

        function onPicked(path: string): void {
            if (root.formOpen)
                root.activeForm.picked(path);
        }
    }

    Connections {
        target: Network

        // Joined: the key's box closes; the details close once their network
        // isn't connected any more. An nmcli form closes when its join ends
        // (joinFinished): NetworkManager reports the network connected before
        // the join's last step, and closeRow() would cancel the join and
        // delete its profile.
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

    // A part of the list (its rows at the top of its content), drawn only
    // while some of it is in the list's view (`middleIn`: its middle,
    // strictly above the bottom edge, so a row cut at its middle or above
    // has none): the software renderer draws icons (Shapes) past the list's
    // clip, and every row is made. Keeps its height either way. Unfolded,
    // the whole list is in view.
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

    // A Wi-Fi network's row: the connected one lit while no box is open; in
    // its open box (`head`) the box is lit instead
    component WifiItem: ItemRow {
        id: net

        property var modelData
        property bool head: false
        // Its icons; a row cut by the list's edge past its middle (under the
        // fade) has none
        property bool iconsShown: true
        readonly property bool busy: Network.busyWith(modelData)

        // Two lines high with one line too: every row of the lists is one
        // height
        implicitHeight: Theme.rowHeightTall
        // Unsupported (WEP, ...): dimmed, no clicks
        enabled: Network.supported(modelData)
        selected: !head && modelData.connected && root.openFor === ""
        title: modelData.name
        subtitle: root.openSubtitle(modelData)
        subtitleColor: Network.failed(modelData) ? Theme.bad : Theme.inkMuted
        // A click on the open row closes its details; a form closes with
        // Cancel or Esc only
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

        // Live strength over the unlit arcs (Lucide's partial Wi-Fi icons
        // lie on the full one)
        lead: Item {
            implicitWidth: Theme.iconSize
            implicitHeight: Theme.iconSize
            // opacity, not visible: the row keeps its shape
            opacity: net.iconsShown ? 1 : 0

            Icon {
                path: Icons.wifi
                color: Theme.dotIdle
            }

            Icon {
                path: root.barsPath(Network.signalBars(net.modelData))
                color: net.modelData.connected ? Theme.accentInk : Theme.ink
            }
        }

        tag: Icon {
            visible: Network.secured(net.modelData)
            opacity: net.iconsShown ? 1 : 0
            implicitWidth: Theme.smallFontSize
            implicitHeight: Theme.smallFontSize
            path: Icons.lock
            color: Theme.inkMuted
        }

        // A busy row's Cancel, without the pointer (its form has its own)
        trailing: Button {
            visible: net.busy && !net.head
            text: "Cancel"
            onClicked: Network.cancel(net.modelData)
        }

        // Under the pointer: Forget (saved ones) and Connect; the connected
        // row has its buttons in its box, a busy one its Cancel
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

    // Off, blocked, or nothing found yet (whatever box was open: it waits);
    // as high as the list while fixed (and Other network's row with it while
    // the radio is off)
    EmptyState {
        id: empty

        Layout.preferredHeight: root.rowsFixed ? root.rowsRoom + (root.otherRowWanted ? 0 : root.spacing + otherRow.implicitHeight) : -1
        visible: root.emptyWanted
        text: root.wifiBlocked ? "Wi-Fi is blocked" : !Network.wifiEnabled ? "Wi-Fi is off" : "Scanning"
        reason: root.wifiBlocked ? "A hardware switch or rfkill turned it off" : ""
    }

    // The rows up to the open one, its box, the rest; every row made (a
    // short list), so the box's place is always known
    ScrollBox {
        id: list

        Layout.preferredHeight: root.unfolded ? contentHeight : root.foldedHeight
        visible: root.listShown
        room: root.unfolded ? Infinity : root.listRoom
        spacing: Theme.rowGap
        // Grown for a box that just opened (or its form grew): it shows
        onHeightChanged: root.showOpen(true)

        // Holds the order while the pointer is anywhere on the list (on the
        // rows' column: their own hover still works)
        HoverHandler {
            onHoveredChanged: root.holdOrder(hovered)
        }

        Repeater {
            model: ScriptModel {
                values: root.shownNetworks.slice(0, root.rowBoxOpen ? root.openIndex : root.shownNetworks.length)
            }

            delegate: InView {}
        }

        // The open row's box: the row its head, its lines under it
        Box {
            id: rowBox

            kind: "open"
            visible: root.rowBoxOpen
            // Grown or shrunk by a line: shown again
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

    // A hidden network, or one not in the list (yet): the list's last row,
    // an action that opens in place
    ItemRow {
        id: otherRow

        visible: root.otherRowWanted
        action: true
        title: "Other network"
        onClicked: root.openJoin("")
    }

    // Other network pressed: its row the head of its box, the hidden
    // network's join under it
    Box {
        id: otherBox

        kind: "open"
        visible: root.otherOpen
        onImplicitHeightChanged: root.showOpen(true)

        ItemRow {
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

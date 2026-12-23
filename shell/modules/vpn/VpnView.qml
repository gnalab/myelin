pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.island
import qs.controls
import qs.patterns
import qs.theme
import qs.widgets

// VPN panel: a PanelHeader with the state and a switch (one source's, or Vpn.toggleAll for
// several), then per source: Missing, its note, a login, its kill switch row and its list (servers,
// profiles, exit nodes). Several sources get a section each with their own switch.
PanelView {
    id: root

    readonly property var sources: Vpn.sources
    readonly property bool single: sources.length === 1
    readonly property var only: single ? sources[0] : null

    // Green while connected, never red
    dockLive: ({
            color: Vpn.connected ? Theme.good : Theme.inkMuted
        })

    Binding {
        target: Vpn
        property: "viewing"
        value: root.active
    }

    // For the key help (a password form's keys: FormField)
    keys: [
        {
            keys: "Tab",
            text: "The next line of a password form"
        },
        {
            keys: "Enter",
            text: "Connect with what was typed"
        },
        {
            keys: "Esc",
            text: "Cancel the password form, else close"
        }
    ]
    helpQuestion: true
    // A password form takes the keys; closing the panel drops every form and what was typed
    wantsKeyboard: sources.some(s => s.rows.some(r => (r.asks ?? []).length > 0))
    onActiveChanged: {
        if (active) {
            hideHelp();
            // A password form's field keeps the focus it took (keys it doesn't use reach the view)
            if (!wantsKeyboard)
                forceActiveFocus();
        } else {
            Vpn.cancelAsks();
        }
    }
    Keys.onPressed: event => {
        event.accepted = root.helpKey(event, true);
    }

    header: PanelHeader {
        title: Vpn.title
        status: Vpn.subtitle

        trailing: Switch {
            visible: root.single ? root.only.canToggle : root.sources.some(s => s.canToggle)
            enabled: !root.sources.some(s => s.busy)
            name: "VPN"
            checked: root.single ? root.only.connected : Vpn.connected
            onClicked: root.single ? Vpn.toggle(root.only.kind, !checked) : Vpn.toggleAll(!checked)
        }
    }

    EmptyState {
        visible: root.sources.length === 0
        text: "No VPN found"
        reason: Vpn.findable
    }

    Repeater {
        model: ScriptModel {
            values: root.sources.map(s => s.kind)
        }

        SourceBlock {}
    }

    component SourceBlock: ColumnLayout {
        id: block

        required property string modelData
        required property int index
        readonly property var src: root.sources.find(s => s.kind === modelData) ?? null
        readonly property bool hasRows: src !== null && src.rows.length > 0
        readonly property var missing: src?.missing ?? null

        Layout.fillWidth: true
        spacing: Theme.rowGap

        // Several sources: before each section, the first too (it parts it from the header)
        Divider {
            visible: !root.single
        }

        Section {
            visible: !root.single
            title: block.src?.title ?? ""
            status: block.src !== null && block.src.connected ? block.src.subtitle : ""

            trailing: Switch {
                visible: block.src !== null && block.src.canToggle
                enabled: block.src !== null && !block.src.busy
                name: block.src?.title ?? ""
                checked: block.src !== null && block.src.connected
                onClicked: Vpn.toggle(block.modelData, !checked)
            }
        }

        Missing {
            tool: block.missing
        }

        // Logged out
        EmptyState {
            visible: block.missing === null && block.src !== null && block.src.canLogin
            text: block.src?.note ?? ""
            reason: `${block.src?.title ?? ""} needs a login`
        }

        Button {
            Layout.alignment: Qt.AlignHCenter
            visible: block.missing === null && block.src !== null && block.src.canLogin
            enabled: block.src !== null && !block.src.busy
            kind: "primary"
            text: block.src?.loginText ?? ""
            onClicked: Vpn.login(block.modelData)
        }

        // The note (no status, a failed action) and a command that helps
        ColumnLayout {
            id: note

            Layout.fillWidth: true
            Layout.leftMargin: Theme.rowPadding
            Layout.rightMargin: Theme.rowPadding
            visible: block.missing === null && block.src !== null && !block.src.canLogin && (block.src.note !== "" || block.src.hint !== "")
            spacing: Theme.gapTight

            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: block.src?.note ?? ""
                textFormat: Text.PlainText
                role: "secondary"
                tone: block.src !== null && block.src.noteBad ? "bad" : ""
                wrapMode: Text.Wrap
            }

            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: block.src?.hint ?? ""
                textFormat: Text.PlainText
                role: "code"
                wrapMode: Text.WrapAnywhere
            }
        }

        // Not clickable: the switch is the control
        ItemRow {
            id: killRow

            visible: block.src !== null && block.src.killSwitch !== null
            clickable: false
            title: "Kill switch"

            lead: Icon {
                name: "shield"
                color: Theme.inkDim
            }

            trailing: Switch {
                name: "Kill switch"
                enabled: block.src !== null && !block.src.busy
                checked: block.src !== null && block.src.killSwitch === true
                onClicked: Vpn.setKillSwitch(block.modelData, !checked)
            }
        }

        Label {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.rowPadding
            visible: block.src !== null && !block.hasRows && block.src.emptyText !== ""
            text: block.src?.emptyText ?? ""
            role: "secondary"
        }

        Divider {
            visible: root.single && block.hasRows
        }

        Section {
            visible: root.single && block.hasRows
            title: block.src?.listTitle ?? ""
        }

        ListBox {
            visible: block.hasRows
            values: block.src !== null ? block.src.rows.map(r => r.id) : []

            delegate: VpnRow {
                kind: block.modelData
            }
        }
    }

    // A list row: a click picks it (server, exit node) or its hover buttons connect a profile.
    // A row asking for secrets opens a temporary box (the panel keeps its lists' rooms) with a
    // password line per entry and Cancel/Connect, read-only while connecting; the focused field's
    // line scrolls into view. Typed text lives only in the fields, goes to Vpn.answer() once, and
    // is destroyed with the form.
    component VpnRow: ColumnLayout {
        id: vrow

        required property string modelData
        property string kind
        readonly property var src: root.sources.find(s => s.kind === kind) ?? null
        readonly property var r: Vpn.row(kind, modelData) ?? {
            name: "",
            detail: "",
            current: false,
            connecting: false,
            offline: false,
            error: false,
            asks: [],
            wrong: false
        }
        readonly property var asks: r.asks ?? []
        readonly property bool asking: asks.length > 0
        property var fields: []

        function submit(): void {
            const values = {};
            for (const f of fields)
                values[f.entry] = f.text;
            Vpn.answer(kind, modelData, values);
        }
        function cancel(): void {
            Vpn.cancelAsk(kind);
        }
        // The box's head, then the focused field's line, in the list's view (and the body's while that
        // scrolls too); after layout
        function showForm(): void {
            const list = ListView.view as ListBox;
            const field = fields.find(f => f.activeFocus) ?? null;
            if (list === null || !asking)
                return;
            list.revealItem(boxHead);
            let line = field;
            while (line !== null && (line as AskLine) === null)
                line = line.parent;
            if (line !== null)
                list.revealItem(line);
        }

        width: ListView.view ? ListView.view.width : implicitWidth
        spacing: 0

        onAskingChanged: if (asking)
            Qt.callLater(() => vrow.fields[0]?.forceActiveFocus())
        // Refused: select the text once the field turns editable (that change drops a selection
        // made in the same update)
        readonly property bool wrong: r.wrong ?? false
        onWrongChanged: if (wrong)
            Qt.callLater(() => vrow.fields[0]?.selectAll())

        // For its FormFields: read-only while connecting
        readonly property QtObject askForm: QtObject {

            readonly property bool busy: vrow.r.connecting

            function submit(): void {
                vrow.submit();
            }

            function cancel(): void {
                vrow.cancel();
            }

            function reveal(): void {
                Qt.callLater(vrow.showForm);
            }
        }

        VpnItem {
            owner: vrow
            visible: !vrow.asking
        }

        Box {
            kind: "open"
            temporary: true
            visible: vrow.asking

            VpnItem {
                id: boxHead

                owner: vrow
                head: true
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: Theme.gapSmall
                Layout.bottomMargin: Theme.gapSmall
                spacing: Theme.gapMedium

                Repeater {
                    model: ScriptModel {
                        values: vrow.asks.map(a => a.id)
                    }
                    onItemAdded: (index, item) => vrow.fields = vrow.fields.concat([(item as AskLine).field])
                    onItemRemoved: (index, item) => vrow.fields = vrow.fields.filter(f => f !== (item as AskLine).field)

                    AskLine {
                        owner: vrow
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: Theme.rowPadding
                    Layout.rightMargin: Theme.rowPadding
                    spacing: Theme.gap

                    Label {
                        Layout.fillWidth: true
                        text: vrow.wrong ? "Wrong password?" : ""
                        role: "secondary"
                        tone: "bad"
                    }

                    Button {
                        size: "form"
                        text: "Cancel"
                        onClicked: vrow.cancel()
                    }

                    Button {
                        size: "form"
                        kind: "primary"
                        text: "Connect"
                        enabled: !vrow.r.connecting
                        onClicked: vrow.submit()
                    }
                }
            }
        }
    }

    // `head`: heads an open box (the box is lit, not the row)
    component VpnItem: ItemRow {
        id: vitem

        required property VpnRow owner
        property bool head: false

        title: vitem.owner.r.name
        subtitle: vitem.owner.r.error ? vitem.owner.r.detail : vitem.owner.r.connecting ? "Connecting" : ""
        subtitleColor: vitem.owner.r.error ? Theme.bad : Theme.inkMuted
        selected: vitem.owner.r.current && !vitem.head
        actionsOnSelect: false
        onClicked: {
            if (vitem.owner.src !== null && vitem.owner.src.canPick && !vitem.owner.r.current && !vitem.owner.asking && !vitem.owner.r.connecting)
                Vpn.pick(vitem.owner.kind, vitem.owner.modelData);
        }

        lead: StatusDot {
            implicitWidth: Theme.statusDotSmall
            implicitHeight: Theme.statusDotSmall
            color: vitem.owner.r.current ? Theme.accentInk : Theme.dotIdle
        }

        trailing: [
            Label {
                visible: !vitem.owner.r.error && !vitem.owner.r.connecting
                text: vitem.owner.r.detail
                textFormat: Text.PlainText
                role: "secondary"
                tone: vitem.owner.r.offline ? "warn" : ""
            },
            Button {
                visible: vitem.owner.r.connecting && vitem.owner.src !== null && vitem.owner.src.canCancel
                text: "Cancel"
                onClicked: Vpn.cancel(vitem.owner.kind, vitem.owner.modelData)
            }
        ]

        actions: [
            Button {
                visible: vitem.owner.src !== null && vitem.owner.src.rowButtons && !vitem.owner.r.current && !vitem.owner.r.connecting && !vitem.owner.asking
                text: "Connect"
                onClicked: Vpn.pick(vitem.owner.kind, vitem.owner.modelData)
            },
            Button {
                visible: vitem.owner.src !== null && vitem.owner.src.rowButtons && vitem.owner.r.current
                text: "Disconnect"
                onClicked: Vpn.drop(vitem.owner.kind, vitem.owner.modelData)
            }
        ]
    }

    component AskLine: FormRow {
        id: line

        required property string modelData
        required property VpnRow owner
        readonly property alias field: askField

        label: (line.owner.asks.find(a => a.id === line.modelData) ?? {
                label: ""
            }).label

        FormField {
            id: askField

            readonly property string entry: line.modelData

            Layout.fillWidth: true
            form: line.owner.askForm
            password: true
        }
    }
}

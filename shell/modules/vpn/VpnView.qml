pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.island
import qs.controls
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// VPN: a PanelHeader with the connection's state ("VPN connected", where to
// under it) and a switch at its end: with one source its switch, with
// several one for all (on: the first that can be switched, off: every
// connected one; Vpn.toggleAll); then each source
// (Vpn.qml): what is missing for it (Missing: its tool or daemon), its note
// (a failure in bad, the command that helps in the code role), a login
// (Tailscale logged out: an EmptyState and its button), its kill switch (a
// named switch in a list: a row), then its list (servers, profiles, exit
// nodes) under its section. One source: the list's section has the list's
// title. Several: a section per source, its line under the title and its
// switch at its end, Dividers between them. No source: what the panel looks
// for.
PanelView {
    id: root

    readonly property var sources: Vpn.sources
    readonly property bool single: sources.length === 1
    readonly property var only: single ? sources[0] : null

    // The dock's shield: green while connected, never red
    dockLive: ({
            color: Vpn.connected ? Theme.good : Theme.inkMuted
        })

    Binding {
        target: Vpn
        property: "viewing"
        value: root.active
    }

    // A password form takes the keys; closing the panel drops every form
    // (and what was typed)
    wantsKeyboard: sources.some(s => s.rows.some(r => (r.asks ?? []).length > 0))
    onActiveChanged: if (!active)
        Vpn.cancelAsks()

    header: PanelHeader {
        title: Vpn.title
        status: Vpn.subtitle

        trailing: Switch {
            visible: root.single ? root.only.canToggle : root.sources.some(s => s.canToggle)
            enabled: !root.sources.some(s => s.busy)
            name: "VPN"
            checked: root.single ? root.only.connected : Vpn.connected
            onToggled: root.single ? Vpn.toggle(root.only.kind, !checked) : Vpn.toggleAll(!checked)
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

    // One source: its section (several sources), what is missing or wrong,
    // its login, its kill switch, its list
    component SourceBlock: ColumnLayout {
        id: block

        required property string modelData
        required property int index
        readonly property var src: root.sources.find(s => s.kind === modelData) ?? null
        readonly property bool hasRows: src !== null && src.rows.length > 0
        readonly property var missing: src?.missing ?? null

        Layout.fillWidth: true
        spacing: Theme.rowGap

        // Several: a Divider before each section (the first parts it from
        // the header)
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
                onToggled: Vpn.toggle(block.modelData, !checked)
            }
        }

        // Its tool or its daemon isn't there
        Missing {
            tool: block.missing
        }

        // Logged out: what it needs and the button that does it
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

        // What is wrong or going on (no status, a failed action), and a
        // command that helps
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

        // A named switch in a list is a row; read-only, its switch is the
        // control
        ItemRow {
            id: killRow

            visible: block.src !== null && block.src.killSwitch !== null
            clickable: false
            title: "Kill switch"

            lead: Icon {
                path: Icons.shield
                color: Theme.inkDim
            }

            trailing: Switch {
                name: "Kill switch"
                enabled: block.src !== null && !block.src.busy
                checked: block.src !== null && block.src.killSwitch === true
                onToggled: Vpn.setKillSwitch(block.modelData, !checked)
            }
        }

        Label {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.rowPadding
            visible: block.src !== null && !block.hasRows && block.src.emptyText !== ""
            text: block.src?.emptyText ?? ""
            role: "secondary"
        }

        // One source: its list parted from what is above it (the header)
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
            maxRows: Settings.values.vpn.rows

            delegate: VpnRow {
                kind: block.modelData
            }
        }
    }

    // A row of a source's list: lit while current; a click picks it (a
    // server, an exit node), or its buttons under the pointer connect and
    // disconnect it (a profile). Connecting: "Connecting" on its second line
    // and, where the source can end it, Cancel without the pointer. A row
    // that asks for secrets opens a box at the row (design "General rules"
    // J): the row its head, a password line per entry, the action line
    // (Cancel, Connect); read-only while it connects, "Wrong password?" with
    // the text selected when the secrets were refused. What was typed lives
    // in the fields only, goes to Vpn.answer() once and goes with them when
    // the form closes.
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
        // The fields made for the asks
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

        width: ListView.view ? ListView.view.width : implicitWidth
        spacing: 0

        onAskingChanged: if (asking)
            Qt.callLater(() => vrow.fields[0]?.forceActiveFocus())
        // Refused: the text selected for typing it again, once the field is
        // no longer read-only (that change, in the same update, drops a
        // selection)
        readonly property bool wrong: r.wrong ?? false
        onWrongChanged: if (wrong)
            Qt.callLater(() => vrow.fields[0]?.selectAll())

        // The form, as its FormFields take it: read-only while it connects
        readonly property QtObject askForm: QtObject {

            readonly property bool busy: vrow.r.connecting

            function submit(): void {
                vrow.submit();
            }

            function cancel(): void {
                vrow.cancel();
            }

            function reveal(): void {
            }
        }

        VpnItem {
            owner: vrow
            visible: !vrow.asking
        }

        Box {
            kind: "open"
            visible: vrow.asking

            VpnItem {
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

                // The action line: a refusal at its start, the buttons at
                // its end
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

    // The row itself; `head`: the head of its open box (the box is lit,
    // not the row)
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

        // Its detail (latency, kind, country); connecting, Cancel where
        // the source can end it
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

        // A profile's buttons, under the pointer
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

    // A secret's line: its label, its password field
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

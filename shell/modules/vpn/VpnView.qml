pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.island
import qs.ui.controls
import qs.ui.patterns
import qs.theme
import qs.ui.widgets

// VPN panel: a header with the state and a switch (one source's, or Vpn.toggleAll for several), then per
// source: Missing, its note, a login, its kill switch row and its list. Several sources get a section each;
// one source's kill switch is the header's last part. A kill switch row isn't clickable: the switch is the
// control.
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

    // Key help (a password form's keys: FormField)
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
            // A password form's field keeps the focus it took (keys it doesn't use reach the view)
            if (!wantsKeyboard)
                forceActiveFocus();
        } else {
            Vpn.cancelAsks();
        }
    }
    Keys.onPressed: event => {
        event.accepted = root.helpKey(event);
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

        ItemRow {
            visible: root.single && root.only.killSwitch !== null
            clickable: false
            title: "Kill switch"
            glyph: "shield"

            trailing: Switch {
                name: "Kill switch"
                enabled: root.single && !root.only.busy
                checked: root.single && root.only.killSwitch === true
                onClicked: Vpn.setKillSwitch(root.only.kind, !checked)
            }
        }
    }

    EmptyState {
        visible: root.sources.length === 0
        text: "No VPN found"
        reason: Vpn.findable
    }

    // A section per source, titled when there are several
    Repeater {
        model: ScriptModel {
            values: root.sources.map(s => s.kind)
        }

        Section {
            id: block

            required property string modelData
            readonly property var src: root.sources.find(s => s.kind === modelData) ?? null
            readonly property bool hasRows: src !== null && src.rows.length > 0
            readonly property var missing: src?.missing ?? null

            title: root.single ? "" : block.src?.title ?? ""
            status: block.src !== null && block.src.connected ? block.src.subtitle : ""

            trailing: Switch {
                visible: block.src !== null && block.src.canToggle
                enabled: block.src !== null && !block.src.busy
                name: block.src?.title ?? ""
                checked: block.src !== null && block.src.connected
                onClicked: Vpn.toggle(block.modelData, !checked)
            }

            Missing {
                tool: block.missing
            }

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
            Note {
                visible: block.missing === null && block.src !== null && !block.src.canLogin && (text !== "" || code !== "")
                text: block.src?.note ?? ""
                tone: block.src !== null && block.src.noteBad ? "bad" : ""
                code: block.src?.hint ?? ""
            }

            // Several sources: each its kill switch in its section
            ItemRow {
                visible: !root.single && block.src !== null && block.src.killSwitch !== null
                clickable: false
                title: "Kill switch"
                glyph: "shield"

                trailing: Switch {
                    name: "Kill switch"
                    enabled: block.src !== null && !block.src.busy
                    checked: block.src !== null && block.src.killSwitch === true
                    onClicked: Vpn.setKillSwitch(block.modelData, !checked)
                }
            }

            EmptyState {
                standsFor: rowList
                visible: block.src !== null && !block.hasRows && block.src.emptyText !== ""
                text: block.src?.emptyText ?? ""
            }

            // One source: its list a titled section of its own
            Section {
                visible: block.hasRows
                title: root.single ? block.src?.listTitle ?? "" : ""

                ListBox {
                    id: rowList

                    // A row's state replaces its second line
                    lines: 2
                    values: block.src !== null ? block.src.rows.map(r => r.id) : []

                    // A row: a click picks it (server, exit node) or its hover buttons connect a profile. A row
                    // asking for secrets opens into its box: a password line per entry and Cancel/Connect,
                    // read-only while connecting. Typed text lives only in the fields, goes to Vpn.answer()
                    // once, and is destroyed with the form.
                    delegate: Box {
                        id: vrow

                        required property string modelData
                        readonly property var r: Vpn.row(block.modelData, modelData) ?? {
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
                        // Refused: select the text once the field turns editable (that change drops a
                        // selection made in the same update)
                        readonly property bool wrong: r.wrong ?? false
                        property var fields: []

                        function submit(): void {
                            const values = {};
                            for (const f of fields)
                                values[f.entry] = f.text;
                            Vpn.answer(block.modelData, modelData, values);
                        }
                        function cancel(): void {
                            Vpn.cancelAsk(block.modelData);
                        }
                        // The box's head, then the focused field's line, in the list's view (and the body's);
                        // after layout
                        function showForm(): void {
                            const list = vrow.ListView.view as ListBox;
                            const field = fields.find(f => f.activeFocus) ?? null;
                            if (list === null || !asking)
                                return;
                            list.revealItem(rowHead);
                            let line = field;
                            while (line !== null && (line as FormRow) === null)
                                line = line.parent;
                            if (line !== null)
                                list.revealItem(line);
                        }

                        width: ListView.view.width
                        kind: "open"
                        temporary: true
                        opened: vrow.asking

                        onAskingChanged: if (asking)
                            Qt.callLater(() => vrow.fields[0]?.forceActiveFocus())
                        onWrongChanged: if (wrong)
                            Qt.callLater(() => vrow.fields[0]?.selectAll())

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

                        head: ItemRow {
                            id: rowHead

                            title: vrow.r.name
                            // Its kind, location or ping; a state in its place
                            subtitle: vrow.r.connecting ? "Connecting" : vrow.r.detail
                            subtitleColor: vrow.r.error ? Theme.bad : vrow.r.offline && !vrow.r.connecting ? Theme.warn : Theme.inkMuted
                            selected: vrow.r.current
                            actionsOnSelect: false
                            onClicked: {
                                if (block.src !== null && block.src.canPick && !vrow.r.current && !vrow.asking && !vrow.r.connecting)
                                    Vpn.pick(block.modelData, vrow.modelData);
                            }

                            dot: vrow.r.current ? Theme.accentInk : Theme.dotIdle

                            trailing: Button {
                                visible: vrow.r.connecting && block.src !== null && block.src.canCancel
                                text: "Cancel"
                                onClicked: Vpn.cancel(block.modelData, vrow.modelData)
                            }

                            actions: [
                                Button {
                                    visible: block.src !== null && block.src.rowButtons && !vrow.r.current && !vrow.r.connecting && !vrow.asking
                                    text: "Connect"
                                    onClicked: Vpn.pick(block.modelData, vrow.modelData)
                                },
                                Button {
                                    visible: block.src !== null && block.src.rowButtons && vrow.r.current
                                    text: "Disconnect"
                                    onClicked: Vpn.drop(block.modelData, vrow.modelData)
                                }
                            ]
                        }

                        Form {
                            Repeater {
                                model: ScriptModel {
                                    values: vrow.asks.map(a => a.id)
                                }

                                // A password line per secret asked
                                FormRow {
                                    id: line

                                    required property string modelData

                                    label: (vrow.asks.find(a => a.id === line.modelData) ?? {
                                            label: ""
                                        }).label

                                    FormField {
                                        id: askField

                                        readonly property string entry: line.modelData

                                        Layout.fillWidth: true
                                        form: vrow.askForm
                                        password: true
                                        Component.onCompleted: vrow.fields = vrow.fields.concat([askField])
                                        Component.onDestruction: vrow.fields = vrow.fields.filter(f => f !== askField)
                                    }
                                }
                            }

                            FormActions {
                                Label {
                                    Layout.fillWidth: true
                                    text: vrow.wrong ? "Wrong password?" : ""
                                    role: "secondary"
                                    tone: "bad"
                                }

                                Button {
                                    text: "Cancel"
                                    onClicked: vrow.cancel()
                                }

                                Button {
                                    kind: "primary"
                                    text: "Connect"
                                    enabled: !vrow.r.connecting
                                    onClicked: vrow.submit()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

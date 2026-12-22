pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.patterns
import qs.theme
import qs.widgets

import "ServerModel.js" as ServerModel

// Server panel, read-only: per server its name, a line (server.metrics numbers and note, dimmed
// when stale; only the failure, in bad, after a failed read), a coloured state word, and its
// services as non-clickable rows. One server fills the header; several get a section each.
PanelView {
    id: root

    // Red while a server is down or can't be read
    dockLive: ({
            color: Server.anyDown ? Theme.bad : Theme.inkDim
        })

    readonly property var servers: Server.servers
    readonly property bool single: servers.length === 1
    readonly property var only: single ? servers[0] : null

    // The line shows the failure instead of the numbers
    function failed(s: var): bool {
        return ["error", "unreachable", "auth"].includes(s.state) && (s.note ?? "") !== "";
    }

    function line(s: var): string {
        if (failed(s))
            return s.note;
        return [Server.summary(s), s.note ?? ""].filter(t => t !== "").join(" · ");
    }

    function lineTone(s: var): string {
        if (failed(s))
            return "bad";
        return s.stale ? "muted" : "";
    }

    function stateColor(state: string): color {
        return state === "ok" ? Theme.good : state === "loading" || state === "nodata" ? Theme.inkMuted : Theme.bad;
    }

    Binding {
        target: Server
        property: "viewing"
        value: root.active
    }

    // No keys of its own: the key help lists the shared ones
    helpQuestion: true
    helpClosesOnly: true
    onActiveChanged: {
        if (active) {
            hideHelp();
            forceActiveFocus();
        }
    }
    Keys.onPressed: event => {
        event.accepted = root.helpKey(event, true);
    }

    header: PanelHeader {
        visible: root.single
        title: root.only?.name ?? ""
        status: root.only !== null ? root.line(root.only) : ""
        statusTone: root.only !== null ? root.lineTone(root.only) : ""

        trailing: StateWord {
            serverState: root.only?.state ?? ""
        }
    }

    EmptyState {
        visible: root.servers.length === 0
        text: "No servers"
        reason: "server.sources is empty"
    }

    // Single server: its services
    ListBox {
        visible: root.single && (root.only?.services ?? []).length > 0
        values: root.single ? root.only.services.map(v => v.name) : []

        delegate: ServiceRow {
            required property string modelData

            width: ListView.view ? ListView.view.width : implicitWidth
            service: root.only?.services.find(v => v.name === modelData) ?? {
                name: modelData,
                state: "unknown"
            }
        }
    }

    // Several servers: a section each
    ListBox {
        visible: root.servers.length > 1
        values: root.servers.length > 1 ? root.servers.map(s => s.name) : []

        delegate: ServerBlock {}
    }

    component StateWord: Label {
        property string serverState

        text: ServerModel.stateText(serverState)
        role: "secondary"
        color: root.stateColor(serverState)
        font.weight: Font.DemiBold
    }

    component ServiceRow: ItemRow {
        id: row

        property var service

        clickable: false
        title: service.name

        lead: StatusDot {
            color: ({
                    up: Theme.good,
                    down: Theme.bad,
                    pending: Theme.warn,
                    maintenance: Theme.inkMuted
                })[row.service.state] ?? Theme.dotIdle
        }

        trailing: Label {
            text: ServerModel.serviceText(row.service.state)
            role: "secondary"
            color: Theme.inkMuted
        }
    }

    component ServerBlock: ColumnLayout {
        id: block

        required property string modelData
        required property int index
        readonly property var s: root.servers.find(x => x.name === modelData) ?? {
            name: modelData,
            state: "loading",
            note: "",
            services: [],
            stale: false
        }

        width: ListView.view ? ListView.view.width : implicitWidth
        spacing: Theme.rowGap

        Divider {
            visible: block.index > 0
        }

        Section {
            title: block.s.name
            status: root.line(block.s)
            statusTone: root.lineTone(block.s)

            trailing: StateWord {
                serverState: block.s.state
            }
        }

        Repeater {
            model: block.s.services

            ServiceRow {
                required property var modelData

                Layout.fillWidth: true
                service: modelData
            }
        }
    }
}

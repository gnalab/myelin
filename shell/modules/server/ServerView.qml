pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.patterns
import qs.theme
import qs.widgets

import "ServerModel.js" as ServerModel

// Server: read-only status of the servers in server.sources. A server: its
// name, a line under it (its numbers, server.metrics, and a note, dimmed
// while they are kept from before a failed read; what failed alone, in
// bad, when a read failed, got no answer or was refused), its
// state word at its end (good while reachable, bad while down, unreachable,
// refused or failing, muted while it checks or finds nothing), then its
// services (a dot and running / stopped / pending / maintenance / unknown),
// rows nothing happens on (they don't light). One server: its name and
// state are the panel's header, its services the body. Several: a section
// per server, Dividers between them, all in one list that scrolls.
// Restart/reboot buttons are a separate decision.
PanelView {
    id: root

    // The dock's server: red while one is down or can't be read
    dockLive: ({
            color: Server.anyDown ? Theme.bad : Theme.inkDim
        })

    readonly property var servers: Server.servers
    readonly property bool single: servers.length === 1
    readonly property var only: single ? servers[0] : null

    // Its line says what failed (a failed read, no answer, a refused login)
    function failed(s: var): bool {
        return ["error", "unreachable", "auth"].includes(s.state) && (s.note ?? "") !== "";
    }

    // A server's line: what failed, else its numbers and its note
    function line(s: var): string {
        if (failed(s))
            return s.note;
        return [Server.summary(s), s.note ?? ""].filter(t => t !== "").join(" · ");
    }

    // Its line's tone: red for what failed, dimmed for numbers kept from
    // before (stale)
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

    // One server: its name, its line and its state word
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

    // One server's services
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

    // Several: a section per server
    ListBox {
        visible: root.servers.length > 1
        values: root.servers.length > 1 ? root.servers.map(s => s.name) : []

        delegate: ServerBlock {}
    }

    // A server's state as a word in its colour
    component StateWord: Label {
        property string serverState

        text: ServerModel.stateText(serverState)
        role: "secondary"
        color: root.stateColor(serverState)
        font.weight: Font.DemiBold
    }

    // A service: read-only, nothing happens on a click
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

    // A server among several: a Divider before it (but the first), its
    // section (name, line, state word), its services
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

pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.ui.patterns
import qs.theme
import qs.ui.widgets

import "ServerModel.js" as ServerModel

// Server panel, read-only: per server its name, a line (server.metrics and note, dimmed when stale; only the
// failure after a failed read), a state word and its services. One server fills the header; several are a
// list of Boxes, each headed by its server.
PanelView {
    id: root

    dockLive: ({
            color: Server.anyDown ? Theme.bad : Theme.inkDim
        })

    readonly property var servers: Server.servers
    readonly property bool single: servers.length === 1
    readonly property var only: single ? servers[0] : null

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

    function stateTone(state: string): string {
        return state === "ok" ? "good" : state === "loading" || state === "nodata" ? "muted" : "bad";
    }

    function serviceDot(state: string): color {
        return ({
                up: Theme.good,
                down: Theme.bad,
                pending: Theme.warn,
                maintenance: Theme.inkMuted
            })[state] ?? Theme.dotIdle;
    }

    Binding {
        target: Server
        property: "viewing"
        value: root.active
    }

    helpQuestion: true
    helpClosesOnly: true
    onActiveChanged: {
        if (active)
            forceActiveFocus();
    }
    Keys.onPressed: event => {
        event.accepted = root.helpKey(event);
    }

    header: PanelHeader {
        visible: root.single
        title: root.only?.name ?? ""
        status: root.only !== null ? root.line(root.only) : ""
        statusTone: root.only !== null ? root.lineTone(root.only) : ""

        trailing: StateWord {
            text: ServerModel.stateText(root.only?.state ?? "")
            tone: root.stateTone(root.only?.state ?? "")
        }
    }

    EmptyState {
        visible: root.servers.length === 0
        text: "No servers"
        reason: "server.sources is empty"
    }

    ListBox {
        visible: root.single && (root.only?.services ?? []).length > 0
        values: root.single ? root.only.services.map(v => v.name) : []

        delegate: ItemRow {
            id: service

            required property string modelData
            readonly property string serviceState: root.only?.services.find(v => v.name === modelData)?.state ?? "unknown"

            width: ListView.view.width
            clickable: false
            title: modelData
            dot: root.serviceDot(serviceState)

            trailing: Label {
                text: ServerModel.serviceText(service.serviceState)
                role: "secondary"
                tone: "muted"
            }
        }
    }

    // A Box per server: its name over its line, its services under it
    ListBox {
        id: serverList

        visible: root.servers.length > 1
        kind: "boxes"
        values: root.servers.length > 1 ? root.servers.map(s => s.name) : []

        delegate: Box {
            id: block

            required property string modelData
            readonly property var s: root.servers.find(x => x.name === modelData) ?? {
                name: modelData,
                state: "loading",
                note: "",
                services: [],
                stale: false
            }
            readonly property string tone: root.lineTone(s)

            width: ListView.view.width

            head: ItemRow {
                lines: 2
                clickable: false
                title: block.s.name
                subtitle: root.line(block.s)
                subtitleColor: block.tone === "bad" ? Theme.bad : block.tone === "muted" ? Theme.inkMuted : Theme.inkDim

                trailing: StateWord {
                    text: ServerModel.stateText(block.s.state)
                    tone: root.stateTone(block.s.state)
                }
            }

            Repeater {
                model: block.s.services

                ItemRow {
                    id: boxService

                    required property var modelData

                    clickable: false
                    title: modelData.name
                    dot: root.serviceDot(modelData.state)

                    trailing: Label {
                        text: ServerModel.serviceText(boxService.modelData.state)
                        role: "secondary"
                        tone: "muted"
                    }
                }
            }
        }
    }
}

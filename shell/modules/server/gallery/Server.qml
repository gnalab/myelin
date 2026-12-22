pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.lib
import qs.services

import "ServerModel.js" as ServerModel

// Gallery fixture for Server.qml: the world's servers with their defaults, through ServerModel.js.
Singleton {
    readonly property var data: Fixture.world.server ?? {}
    property bool viewing: false
    readonly property var metrics: Settings.values.server.metrics

    readonly property var servers: (data.servers ?? []).map(s => Object.assign({
                state: "ok",
                note: "",
                uptime: -1,
                cpu: -1,
                mem: -1,
                disk: -1,
                load: -1,
                services: [],
                stale: false
            }, s))
    readonly property bool anyDown: ServerModel.anyDown(servers)

    function summary(s: var): string {
        return ServerModel.summary(s, metrics, Format.uptimeText);
    }

    function refresh(): void {
    }
}

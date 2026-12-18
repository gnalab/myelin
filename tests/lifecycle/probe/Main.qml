// The probe's runtime: an IPC target, Connections on a test singleton and on
// IslandState, a window per screen; every life event counted in ProbeLog
import QtQuick
import Quickshell
import Quickshell.Io

import qs.island
import qs.services

Scope {
    Component.onCompleted: {
        ProbeLog.created++;
        ProbeLog.alive++;
        console.log("probe main created");
    }
    Component.onDestruction: {
        ProbeLog.alive--;
        console.log("probe main destroyed");
    }

    IpcHandler {
        target: "probe"

        function ping(): string {
            return "pong";
        }
    }

    Connections {
        target: ProbeLog

        function onFired(): void {
            ProbeLog.pings++;
        }
    }

    Connections {
        target: IslandState

        function onModeChanged(): void {
            ProbeLog.modes++;
        }
    }

    Variants {
        model: Quickshell.screens

        FloatingWindow {
            required property var modelData

            screen: modelData
            implicitWidth: 10
            implicitHeight: 10
            Component.onCompleted: ProbeLog.windows++
            Component.onDestruction: ProbeLog.windows--
        }
    }
}

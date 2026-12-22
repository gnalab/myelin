import QtQuick
import Quickshell
import Quickshell.Io

import qs.services

Scope {
    Component.onCompleted: ProbeLog.noen++

    IpcHandler {
        target: "noen"

        function ping(): string {
            return "noen";
        }
    }
}

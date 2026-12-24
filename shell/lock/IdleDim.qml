pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.services
import qs.theme

// A DimWindow on every monitor while Idle.dimmed and while it brightens (the first input fades it out over
// idleLiftDuration; dimmed again, it turns back from where it is). On `mainOutput` it leaves `hole` out.
Scope {
    id: root

    property string mainOutput: ""
    property rect hole: Qt.rect(0, 0, 0, 0)

    // While dimmed and until it has brightened
    property bool shown: Idle.dimmed

    Connections {
        target: Idle

        function onDimmedChanged(): void {
            if (Idle.dimmed) {
                brighten.stop();
                root.shown = true;
            } else {
                brighten.restart();
            }
        }
    }

    Timer {
        id: brighten

        interval: Theme.idleLiftDuration
        onTriggered: root.shown = false
    }

    Variants {
        model: root.shown ? Quickshell.screens : []

        DimWindow {
            required property var modelData
            screen: modelData
            dimmed: Idle.dimmed
            hole: modelData.name === root.mainOutput ? root.hole : Qt.rect(0, 0, 0, 0)
        }
    }
}

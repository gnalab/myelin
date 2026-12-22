import QtQuick

import qs.island

PanelView {
    id: root

    readonly property bool probeMarker: true

    dockLive: ProbeState.live
    docked: ProbeState.docked

    Text {
        text: "probe " + root.viewId
    }
}

// The probe's panel in modules-probe, there while probe.enable is true.
pragma ComponentBehavior: Bound

import QtQuick

import qs.services
import qs.modules.probe as M_probe

Item {
    id: root

    // The open panel (IslandBody's)
    property Item current: null

    anchors.fill: parent

    Repeater {
        model: Settings.moduleOn("probe") ? 1 : 0

        M_probe.ProbeView {
            id: probeView
            viewId: "probe"
            active: root.current === probeView
        }
    }
}

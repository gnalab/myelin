// The probe's bar part in modules-probe, null while probe.enable is false.
pragma ComponentBehavior: Bound

import QtQuick

import qs.services
import qs.modules.probe as M_probe

QtObject {
    readonly property var parts: ({
            "probe": Settings.moduleOn("probe") ? probePart : null
        })

    readonly property Component probePart: Component {
        M_probe.ProbePart {}
    }
}

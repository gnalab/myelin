// Hand-written: a module with a bar part adds its import, its line in
// `parts` and its Component here (see Modules.qml).
pragma ComponentBehavior: Bound

import QtQuick

import qs.services
import qs.modules.tray as M_tray

// Every module bar part, by its name (BarPartSpec.name): a Component
// BarView's zones load while its module is on (<module>.enable), null
// while it is off (a known name that takes no room). Not a singleton:
// Settings imports this folder, and Qt compiles every singleton of a
// folder it imports.
QtObject {
    readonly property var parts: ({
            "tray": Settings.moduleOn("tray") ? trayPart : null
        })

    readonly property Component trayPart: Component {
        M_tray.TrayPart {}
    }
}

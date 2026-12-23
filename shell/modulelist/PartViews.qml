// A module with a bar part adds its import, its line in `parts` and its
// Component here (see Modules.qml).
pragma ComponentBehavior: Bound

import QtQuick

import qs.services
import qs.modules.tray as M_tray

// Every module bar part by name (BarPartSpec.name): a Component while its module is on, null while off (a
// known name that takes no room). Not a singleton: Settings imports this folder, and Qt compiles every
// singleton of a folder it imports.
QtObject {
    readonly property var parts: ({
            "tray": Settings.moduleOn("tray") ? trayPart : null
        })

    readonly property Component trayPart: Component {
        M_tray.TrayPart {}
    }
}

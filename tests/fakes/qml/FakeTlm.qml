pragma Singleton

import QtQuick
import Quickshell

// ToplevelManager for a copy that reads it (the copy reads FakeTlm.): the
// focused toplevel and the open ones, set by the test
Singleton {
    property var activeToplevel: null
    property QtObject toplevels: QtObject {
        property var values: []
    }
}

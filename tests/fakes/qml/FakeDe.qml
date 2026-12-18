pragma Singleton

import QtQuick
import Quickshell

// DesktopEntries (and Quickshell.iconPath) for a copy that reads them (the
// copy reads FakeDe.): entries by id or startup class (lower case), set by
// the test; every icon exists
Singleton {
    property var entries: ({})
    property QtObject applications: QtObject {
        property var values: [1]
    }

    function heuristicLookup(name: string): var {
        return entries[name.toLowerCase()] ?? null;
    }

    function iconPath(name: string, check: bool): string {
        return "image://icon/" + name;
    }
}

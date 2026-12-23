pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import "../lib/Json.js" as Json

// Short layout names for the bar and the lock screen ("English (US)" -> "EN"), from xkb-layouts.json beside
// this file (built from xkeyboard-config by packaging/xkb-layouts.py). An unknown name, or every name
// without the file (the shell run from the repo), gets its first two letters.
Singleton {
    id: root

    // Description -> indicator ("German (no dead keys)" -> "de")
    readonly property var names: parse(file.text())

    function parse(text: string): var {
        const v = Json.parse(text);
        return v !== null && typeof v === "object" ? v : {};
    }

    // Upper case
    function shortName(name: string): string {
        const known = root.names[name];
        return (typeof known === "string" && known !== "" ? known : name.trim().substring(0, 2)).toUpperCase();
    }

    FileView {
        id: file

        path: Quickshell.shellPath("services/xkb-layouts.json")
        blockLoading: true
        printErrors: false
    }
}

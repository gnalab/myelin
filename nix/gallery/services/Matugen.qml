pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.lib

// Gallery fixture for services/Matugen.qml: the island's wallpaper as the service finds it, and the world's
// `matugen` ({ dark, light }: each role's "#rrggbb") instead of a run; none by default (GNOME's colours)
Singleton {
    property string outputName: ""
    readonly property string wallpaper: Paths.local(Bus.wallpaperFor(outputName))
    readonly property var scheme: Fixture.world.matugen ?? null
}

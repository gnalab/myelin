pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Gallery fixture for theme/Matugen.qml: the world's `matugen` ({ dark, light }: each role's "#rrggbb")
// instead of a run; none by default (GNOME's colours)
Singleton {
    property string outputName: ""
    readonly property var scheme: Fixture.world.matugen ?? null
}

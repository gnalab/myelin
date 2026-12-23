pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Matugen.qml: the scheme from the world's
// `matugen` ({ dark, light }: each Material You role's "#rrggbb" by name, as
// matugen made it for the scenario) instead of a run; none by default (GNOME's
// colours). Theme shows it while theme.source isn't "gnome".
Singleton {
    property string outputName: ""
    readonly property var scheme: Fixture.world.matugen ?? null
}

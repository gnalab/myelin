pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Gallery fixture for theme/GnomeTheme.qml: the world's `gnome` (dconf values without quotes; left out:
// unset). The default world is dark and blue.
Singleton {
    readonly property string colorScheme: Fixture.world.gnome?.colorScheme ?? ""
    readonly property string accentColor: Fixture.world.gnome?.accentColor ?? ""
}

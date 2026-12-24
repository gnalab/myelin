// A module singleton that reads Settings: the import cycle Settings ->
// qs.modulelist -> qs.modules.probe -> qs.services must load.
pragma Singleton

import QtQuick
import Quickshell

import qs.settings

Singleton {
    readonly property int interval: Settings.values.probe.interval
}

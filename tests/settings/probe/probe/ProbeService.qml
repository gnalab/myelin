// A module singleton that reads Settings: the import cycle Settings ->
// qs.generated -> qs.modules.probe -> qs.services must load.
pragma Singleton

import QtQuick
import Quickshell

import qs.services

Singleton {
    readonly property int interval: Settings.values.probe.interval
}

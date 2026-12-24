pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Idle.qml: no idle monitors (the dim is a scenario of its own); keepAwake
// starts as the world's idle.keepAwake and takes writes
Singleton {
    property bool keepAwake: Fixture.world.idle?.keepAwake ?? false
    readonly property bool dimmed: false
    // No countdown runs here
    readonly property real lockAt: 0
}

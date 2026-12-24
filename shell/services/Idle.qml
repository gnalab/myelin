pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services.bus
import qs.settings

// Stages after a while without input (ext-idle-notify), each in seconds from the last input (0 = off):
// idle.lock, idle.monitorsOff (input powers them on), idle.suspend, and idle.dim that many seconds before
// the lock stage (the first input lifts it). Every stage respects idle inhibitors; with
// idle.inhibitWhenPlaying a playing player does too (media module on). While locked the lock stage has
// nothing to do, the others run as usual; apps' inhibitors stop counting (only the lock surface shows).
Singleton {
    id: root

    // IPC idle keepAwake, the power panel's Awake: no stage runs; gone after a restart
    property bool keepAwake: false

    readonly property var config: Settings.values.idle
    readonly property bool playing: config.inhibitWhenPlaying && Bus.mediaPlaying
    readonly property bool running: !keepAwake && !playing
    readonly property bool dimmed: dimStage.isIdle && !Lock.active
    // While dimmed: when the lock stage will lock (Date.now() ms); 0 otherwise
    property real lockAt: 0
    onDimmedChanged: lockAt = dimmed ? Date.now() + (config.lock - dimStage.timeout) * 1000 : 0

    function lockIdle(idle: bool): void {
        if (idle)
            Lock.lock();
    }

    function monitorsIdle(idle: bool): void {
        if (idle)
            Compositor.powerOffMonitors();
        else
            Compositor.powerOnMonitors();
    }

    function suspendIdle(idle: bool): void {
        if (idle)
            Quickshell.execDetached(["systemctl", "suspend"]);
    }

    IdleMonitor {
        id: lockStage

        enabled: root.running && root.config.lock > 0
        timeout: root.config.lock
        respectInhibitors: true
        onIsIdleChanged: root.lockIdle(lockStage.isIdle)
    }

    IdleMonitor {
        id: monitorsStage

        enabled: root.running && root.config.monitorsOff > 0
        timeout: root.config.monitorsOff
        respectInhibitors: true
        onIsIdleChanged: root.monitorsIdle(monitorsStage.isIdle)
    }

    // With the lock stage off there is nothing to warn about
    IdleMonitor {
        id: dimStage

        enabled: root.running && root.config.dim > 0 && root.config.lock > 0
        timeout: Math.max(1, root.config.lock - root.config.dim)
        respectInhibitors: true
    }

    IdleMonitor {
        id: suspendStage

        enabled: root.running && root.config.suspend > 0
        timeout: root.config.suspend
        respectInhibitors: true
        onIsIdleChanged: root.suspendIdle(suspendStage.isIdle)
    }
}

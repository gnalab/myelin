pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

import qs.lib
import qs.services

import "Actions.js" as Actions

// Power actions: Awake (Idle.keepAwake, which the panel toggles itself), the
// shell's own lock screen (Lock), logind (systemctl) and the compositor (log
// out), the ones power.actions names (Actions.pick); the power profile from
// power-profiles-daemon. The battery is the core's (services/Battery.qml):
// the bar reads it too.
Singleton {
    id: root

    readonly property var actions: Actions.pick(Settings.values.power.actions, Log)

    // Set once at start by the check below. PowerProfiles is only touched when
    // true: without the daemon it would log a warning on first use.
    property bool profilesAvailable: false
    readonly property int profile: profilesAvailable ? PowerProfiles.profile : PowerProfile.Balanced
    readonly property bool hasPerformance: profilesAvailable && PowerProfiles.hasPerformanceProfile

    function setProfile(value: int): void {
        if (profilesAvailable)
            PowerProfiles.profile = value;
    }

    function run(id: string): void {
        if (id === "lock")
            Lock.lock();
        else if (id === "sleep")
            Quickshell.execDetached(["systemctl", "suspend"]);
        else if (id === "restart")
            Quickshell.execDetached(["systemctl", "reboot"]);
        else if (id === "shutdown")
            Quickshell.execDetached(["systemctl", "poweroff"]);
        else if (id === "logout")
            Compositor.quit();
    }

    // power-profiles-daemon present? A method call (not `busctl status`), so
    // D-Bus activates the daemon if it isn't running yet. Checked once, as
    // Quickshell doesn't retry either. A missing busctl (code -1) leaves the
    // switcher hidden.
    Job {
        command: ["busctl", "--system", "get-property", "org.freedesktop.UPower.PowerProfiles", "/org/freedesktop/UPower/PowerProfiles", "org.freedesktop.UPower.PowerProfiles", "ActiveProfile"]
        onFinished: code => root.profilesAvailable = code === 0
        Component.onCompleted: run()
    }
}

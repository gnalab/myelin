pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

import qs.lib
import qs.services
import qs.settings

import "Actions.js" as Actions

// Power actions (Lock, systemctl, compositor log out) and the power-profiles-daemon profile
Singleton {
    id: root

    readonly property var actions: Actions.pick(Settings.values.power.actions, Log)

    // PowerProfiles is touched only when true: without the daemon it warns on first use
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

    // power-profiles-daemon present? A method call (not `busctl status`) so D-Bus activates it. Checked
    // once; a missing busctl leaves the switcher hidden.
    Job {
        command: ["busctl", "--system", "get-property", "org.freedesktop.UPower.PowerProfiles", "/org/freedesktop/UPower/PowerProfiles", "org.freedesktop.UPower.PowerProfiles", "ActiveProfile"]
        onFinished: code => root.profilesAvailable = code === 0
        Component.onCompleted: run()
    }
}

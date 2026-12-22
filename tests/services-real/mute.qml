//@ pragma StateDir $BASE/myelin
// The notifications' Mute on the real services (Notifications.setMuted
// over Settings): settings.json mutes Bar (test.sh); a mute goes into
// overrides.json's notifications.muted, a list equal to settings.json's
// takes the override out, and with settings.overrides false (this test
// rewrites settings.json) Mute writes nothing and says why.
import QtQuick
import Quickshell

import qs.modules.notifications
import qs.services
import qs.testlib

ShellRoot {
    id: root

    readonly property string settingsFile: Quickshell.env("SETTINGS_FILE")

    // notifications.muted in overrides.json as Settings holds it (undefined:
    // none)
    function overridden(): var {
        return Settings.valueIn(Settings.overrides, "notifications.muted");
    }

    Runner {
        id: t

        prefix: "mute: "

        // The file's text, once read (run's out)
        property var read: null

        // overrides.json's text (empty while it is missing), read again
        // until `good` takes it (the write lands a moment after the change)
        function readOverrides(good: var): var {
            read = run(`cat "${Settings.overridesPath}" 2> /dev/null`);
            return waitFor(() => {
                if (!t.read.done)
                    return false;
                if (good(t.read.out))
                    return true;
                t.read = t.run(`cat "${Settings.overridesPath}" 2> /dev/null`);
                return false;
            }, 5000, "overrides.json as wanted");
        }

        function mutedIn(text: string): var {
            try {
                return JSON.parse(text)?.notifications?.muted ?? null;
            } catch (e) {
                return null;
            }
        }

        steps: [() => t.waitFor(() => JSON.stringify(Notifications.mutedApps) === JSON.stringify(["Bar"]), 10000, "settings.json's muted list"), () => {
                t.check("overrides on: Mute not blocked", Notifications.muteBlocked, "");
                // A mute: the override holds both
                Notifications.muteApp("Foo");
                return t.waitFor(() => JSON.stringify(root.overridden()) === JSON.stringify(["Bar", "Foo"]), 5000, "the override");
            }, () => {
                t.check("mute: muted in the override", root.overridden(), ["Bar", "Foo"]);
                return t.waitFor(() => JSON.stringify(Notifications.mutedApps) === JSON.stringify(["Bar", "Foo"]), 5000, "the muted apps");
            }, () => t.readOverrides(text => t.mutedIn(text) !== null), () => {
                t.check("mute: overrides.json holds it", t.mutedIn(t.read.out), ["Bar", "Foo"]);
                // Back to settings.json's list: the override goes
                Notifications.unmuteApp("Foo");
                return t.waitFor(() => root.overridden() === undefined, 5000, "the override gone");
            }, () => {
                t.check("unmute: the override gone when equal to settings.json", root.overridden() === undefined, true);
                t.check("unmute: settings.json's list stays", Notifications.mutedApps, ["Bar"]);
                return t.readOverrides(text => t.mutedIn(text) === null);
            }, () => {
                t.ok("unmute: overrides.json without it", !t.read.out.includes("muted"), t.read.out);
                // settings.overrides false: Mute refuses
                t.read = t.run(`printf '%s' '{ "settings": { "overrides": false }, "notifications": { "enable": false, "muted": ["Bar"] } }' > "${root.settingsFile}.t" && mv "${root.settingsFile}.t" "${root.settingsFile}"`);
                return t.waitFor(() => !Settings.overridesOn, 10000, "settings.overrides false");
            }, () => {
                t.check("declared: Mute blocked, and why", Notifications.muteBlocked, "Declared in settings.json");
                Notifications.muteApp("Baz");
                return t.hold(500);
            }, () => {
                t.check("declared: no override written", root.overridden(), undefined);
                t.check("declared: the muted apps as declared", Notifications.mutedApps, ["Bar"]);
                return t.readOverrides(text => true);
            }, () => {
                t.ok("declared: overrides.json without it", !t.read.out.includes("Baz"), t.read.out);
            }]
    }
}

pragma ComponentBehavior: Bound
pragma Singleton

import QtCore
import QtQuick
import Quickshell

import qs.lib

import "../lib/Exit.js" as Exit

// The commands the features run (`tools`), looked up on PATH when Tools is created. A missing one gets one
// warning saying what goes without it. A tool added here goes into the packages too (nix/package.nix,
// packaging/).
Singleton {
    id: root

    // By name: its absolute path
    readonly property var found: {
        const found = {};
        for (const c of commands) {
            const p = Paths.local(StandardPaths.findExecutable(c));
            if (p !== "")
                found[c] = p;
        }
        return found;
    }

    // False for a command the table doesn't list
    function available(cmd: string): bool {
        return cmd in found;
    }

    function path(cmd: string): string {
        return found[cmd] ?? "";
    }

    // { cmd, text: "<cmd> not found", reason: `what` } while available(cmd) is false, else null
    function missing(cmd: string, what: string): var {
        return available(cmd) ? null : Exit.notFound(cmd, what);
    }

    // Id as nix/package.nix names it, its commands, whether the shell needs it, what goes without it
    readonly property var tools: [
        {
            id: "cava",
            cmds: ["cava"],
            without: "the bar's synth stays hidden"
        },
        {
            id: "qalc",
            cmds: ["qalc"],
            without: "the launcher calculates nothing"
        },
        {
            id: "cliphist",
            cmds: ["cliphist"],
            without: "the clipboard history keeps nothing"
        },
        {
            id: "wl-clipboard",
            cmds: ["wl-copy", "wl-paste"],
            without: "the clipboard history keeps nothing and copies nothing"
        },
        {
            id: "wtype",
            cmds: ["wtype"],
            without: "a clipboard pick is copied, not pasted"
        },
        {
            id: "coreutils",
            cmds: ["timeout", "env", "sleep", "df"],
            required: true,
            without: "the clipboard history breaks, the launcher starts nothing and the VPN and Server panels run no command"
        },
        {
            id: "grep",
            cmds: ["grep"],
            required: true,
            without: "the clipboard history breaks"
        },
        {
            id: "getent",
            cmds: ["getent"],
            without: "the lock screen shows the login name, not the full name"
        },
        {
            id: "brightnessctl",
            cmds: ["brightnessctl"],
            without: "the built-in display's and the keyboard light's brightness can't be changed"
        },
        {
            id: "ddcutil",
            cmds: ["ddcutil"],
            without: "external monitors get no brightness slider"
        },
        {
            id: "dconf",
            cmds: ["dconf"],
            without: "the island stays dark with the blue accent"
        },
        {
            id: "matugen",
            cmds: ["matugen"],
            without: "the wallpaper and custom themes use GNOME's colours, the theme export writes nothing"
        },
        {
            id: "procps",
            cmds: ["pkill"],
            without: "running kitty and Ghostty don't take an exported theme"
        },
        {
            id: "xdg-terminal-exec",
            cmds: ["xdg-terminal-exec"],
            without: "the launcher can't start apps that need a terminal"
        },
        {
            id: "xdg-utils",
            cmds: ["xdg-open"],
            without: "links in notifications and the Tailscale login page open nothing; the settings page offers Copy in place of Open file"
        },
        {
            id: "pw-metadata",
            cmds: ["pw-metadata"],
            without: "the Play on menu is hidden"
        },
        {
            id: "findutils",
            cmds: ["find"],
            required: true,
            without: "old notification images stay on disk"
        },
        {
            id: "networkmanager",
            cmds: ["nmcli"],
            without: "no WPA-Enterprise or hidden networks to join, no details of the connected Wi-Fi network, no NetworkManager VPN profiles in the VPN panel"
        },
        {
            id: "zenity",
            cmds: ["zenity"],
            without: "no Browse button; the CA file's path is typed"
        },
        {
            id: "systemd",
            cmds: ["systemctl", "busctl", "systemd-run", "systemd-cat"],
            required: true,
            without: "no suspend or power off, apps end with the shell, and the Server panel's local units show as unknown"
        }
    ]
    readonly property var commands: tools.reduce((all, t) => all.concat(t.cmds), [])

    Component.onCompleted: {
        for (const t of tools) {
            const missing = t.cmds.filter(c => !(c in found));
            if (missing.length > 0)
                console.warn(`tools: ${missing.join(", ")} not found on PATH (${t.required ? "required" : "optional"}, ${t.id}): ${t.without}`);
        }
    }
}

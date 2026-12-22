pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.lib

import "../lib/Exit.js" as Exit

// The commands the shell's features run (`tools`): each is looked up on
// PATH once at start, with one `sh` running `command -v`. A tool with a
// command missing gets one warning saying what goes without it; a required
// one says so. Features ask available(cmd) (there, or not looked up yet),
// path(cmd) (found: its path, else "") or missing(cmd, what) (what a Missing
// shows, else null). A tool added here goes into the packages too
// (nix/package.nix, packaging/).
Singleton {
    id: root

    // The lookup ran
    property bool checked: false
    // Each command found, by name: its absolute path
    property var found: ({})

    // A command of the table is on PATH. True until the lookup ran, so a
    // feature doesn't drop out for a moment at start; false for a command
    // the table doesn't list.
    function available(cmd: string): bool {
        return !checked || cmd in found;
    }

    // A command's absolute path, or "" (also until the lookup ran)
    function path(cmd: string): string {
        return found[cmd] ?? "";
    }

    // A missing command in the words every feature uses (patterns/Missing,
    // Exit.notFound): { cmd, text: "<cmd> not found", reason: `what`, what it
    // costs } while available(cmd) is false, else null
    function missing(cmd: string, what: string): var {
        return available(cmd) ? null : Exit.notFound(cmd, what);
    }

    // Each tool (its id as nix/package.nix names it), its commands, whether
    // the shell needs it, what goes without it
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

    // An `sh` that can't start (code -1) looks nothing up: every command
    // stays available, nothing is logged
    Job {
        command: ["sh", "-c", 'for c; do command -v "$c"; done; true', "sh"].concat(root.commands)
        onFinished: (code, out) => {
            if (code === -1)
                return;
            const found = {};
            for (const line of out.split("\n")) {
                if (line.startsWith("/"))
                    found[line.substring(line.lastIndexOf("/") + 1)] = line;
            }
            root.found = found;
            root.checked = true;
            for (const t of root.tools) {
                const missing = t.cmds.filter(c => !(c in found));
                if (missing.length > 0)
                    console.warn(`tools: ${missing.join(", ")} not found on PATH (${t.required ? "required" : "optional"}, ${t.id}): ${t.without}`);
            }
        }
        Component.onCompleted: run()
    }
}

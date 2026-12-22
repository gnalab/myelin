pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.generated
import qs.lib

import "../lib/Exit.js" as Exit

// The commands the shell's features run, from the dependency table
// (packaging/deps.json, listed in generated/Deps.qml): each is looked up on
// PATH once at start, with one `sh` running `command -v`. A tool with a
// command missing gets one warning naming the feature it takes away (the
// table's `without`); a required one says so. Features ask available(cmd)
// (there, or not looked up yet), path(cmd) (found: its path, else "") or
// missing(cmd, what) (what a Missing shows, else null).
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

    readonly property var commands: Deps.tools.reduce((all, t) => all.concat(t.cmds), [])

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
            for (const t of Deps.tools) {
                const missing = t.cmds.filter(c => !(c in found));
                if (missing.length > 0)
                    console.warn(`tools: ${missing.join(", ")} not found on PATH (${t.need === "required" ? "required" : "optional"}, ${t.id}): ${t.without}`);
            }
        }
        Component.onCompleted: run()
    }
}

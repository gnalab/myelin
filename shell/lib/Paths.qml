pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Where myelin keeps its files and reads sysfs, and the private folder and files made before a first read.
// Imports only QtQuick, QtQml and Quickshell: every layer may use it.
Singleton {
    id: root

    // The state folder: $XDG_STATE_HOME/myelin, else ~/.local/state/myelin (the root file's `//@ pragma
    // StateDir`). Quickshell makes it on first read with the umask's mode; prepare() makes it private.
    readonly property string state: Quickshell.stateDir

    // The sysfs root: $MYELIN_SYSFS (a fake tree in the offscreen tests), else /sys
    readonly property string sysfs: Quickshell.env("MYELIN_SYSFS") || "/sys"

    // A file URL (as StandardPaths gives one) as a path, percent-encoding decoded; "" for another URL
    function local(url: url): string {
        const s = String(url);
        return s.startsWith("file://") ? decodeURIComponent(s.substring(7)) : "";
    }

    // A path a user wrote, with "~" and "~/…" as the home folder
    function expand(p: string): string {
        const home = Quickshell.env("HOME") ?? "";
        return p === "~" ? home : p.startsWith("~/") ? home + p.substring(1) : p;
    }

    // Makes the folder `dir` 0700 (also an existing one) and each of `files` (empty, 600) where missing,
    // then calls done(code), 0 when all are there. FileView would create a missing file only on its first
    // write, with the umask's modes. Each call runs its own process, so calls in one turn don't cut each
    // other short.
    function prepare(dir: string, files: var, done: var): void {
        const job = preparer.createObject(root, {
            done: done
        }) as Process;
        job.command = ["sh", "-c", 'umask 077; mkdir -p "$1" && chmod 700 "$1" || exit 1; shift; for f; do [ -e "$f" ] || : > "$f" || exit 1; done', "sh", dir].concat(files);
        job.running = true;
    }

    Component {
        id: preparer

        Process {
            id: job

            property var done

            onExited: code => {
                job.done(code);
                job.destroy();
            }
        }
    }
}

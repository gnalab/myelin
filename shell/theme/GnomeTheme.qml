pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import qs.lib
import qs.services

// GNOME's color-scheme and accent-color (org.gnome.desktop.interface), read with dconf at start and on
// every change `dconf watch` reports. Needs no GNOME session, schema or GIO module: `dconf read` reads the
// user's database itself, and changes reach `dconf watch` over the session bus. Without dconf or with a
// key unset: dark, blue.
Singleton {
    id: root

    // As dconf has them ("prefer-dark", "purple"); "" when unset or not read. Theme gives them meaning.
    property string colorScheme: ""
    property string accentColor: ""

    readonly property string dir: "/org/gnome/desktop/interface/"

    Component.onCompleted: readKeys()

    function readKeys(): void {
        if (!Tools.available("dconf"))
            return;
        schemeRead.run();
        accentRead.run();
    }

    // A GVariant string as dconf prints it ('prefer-dark'); "" for anything else (no output: unset)
    function parse(text: string): string {
        const m = text.trim().match(/^'([^']*)'$/);
        return m ? m[1] : "";
    }

    function assign(key: string, value: string): void {
        if (key === dir + "color-scheme")
            colorScheme = value;
        else if (key === dir + "accent-color")
            accentColor = value;
    }

    // -1: dconf could not be run (the watch warns); another code (an unreadable database): unset
    function readDone(key: string, code: int, out: string): void {
        if (code === -1)
            return;
        assign(dir + key, parse(out));
        if (code !== 0)
            Log.warnOnce("gnome theme", "read", `dconf read failed (exit code ${code}); unread keys count as unset (dark, blue)`);
    }

    Job {
        id: schemeRead

        command: ["dconf", "read", root.dir + "color-scheme"]
        onFinished: (code, out) => root.readDone("color-scheme", code, out)
    }

    Job {
        id: accentRead

        command: ["dconf", "read", root.dir + "accent-color"]
        onFinished: (code, out) => root.readDone("accent-color", code, out)
    }

    // `dconf watch` prints a changed key's path, its new value indented by two spaces ("unset" after a
    // reset), then an empty line. A path ending in "/" is a whole folder (`dconf reset -f`): both keys again.
    function watchLine(line: string): void {
        if (line === "")
            return;
        if (line.startsWith("  ")) {
            const v = line.trim();
            assign(watch.key, v === "unset" ? "" : parse(v));
            watch.key = "";
        } else if (line.endsWith("/")) {
            watch.key = "";
            readKeys();
        } else {
            watch.key = line;
        }
    }

    // On exit (its session bus gone) the keys are read again and the watch restarts 10 s later, for as long
    // as it takes. Without dconf on PATH nothing runs; a dconf that can't start isn't retried.
    Supervised {
        id: watch

        // The key the next value line belongs to
        property string key: ""

        command: ["dconf", "watch", root.dir]
        wanted: Tools.available("dconf")
        backoff: [10000]

        onLine: text => root.watchLine(text)
        onRetrying: root.readKeys()
        onFailedStart: console.warn("gnome theme: dconf could not be started; using dark and blue")
        onCrashed: Log.warnOnce("gnome theme", "watch", "dconf watch stopped; retrying every 10 s (changes made meanwhile show on the next try)")
    }
}

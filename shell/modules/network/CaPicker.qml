pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// CA certificate file chooser: zenity's file selection, through the desktop portal where there is one
// (GDK_DEBUG=portals for GTK 4, GTK_USE_PORTAL=1 for GTK 3). pick(start) opens in an absolute `start`'s
// folder, else home; the choice comes back as picked(path). Cancel (exit 1) and an empty answer bring
// nothing; another exit code warns. stop() ends it, no failure. The Process kills zenity with the view.
Scope {
    id: root

    readonly property bool running: chooser.running

    signal picked(string path)

    function pick(start: string): void {
        if (chooser.running)
            return;
        const folder = start.startsWith("/") ? start.substring(0, start.lastIndexOf("/") + 1) : Quickshell.env("HOME") + "/";
        chooser.command = ["zenity", "--file-selection", "--title=CA certificate", "--file-filter=Certificates | *.pem *.crt *.cer *.der", "--file-filter=All files | *", "--filename=" + folder];
        chooser.stopped = false;
        chooser.running = true;
    }

    function stop(): void {
        if (!chooser.running)
            return;
        chooser.stopped = true;
        chooser.running = false;
    }

    Process {
        id: chooser

        property bool stopped: false

        // The linter types a JS object as QVariantMap, the property is a QVariantHash (converted at
        // runtime). Merged into the shell's environment.
        // qmllint disable incompatible-type
        environment: ({
                GDK_DEBUG: "portals",
                GTK_USE_PORTAL: "1"
            })
        // qmllint enable incompatible-type

        onExited: code => {
            if (stopped)
                return;
            const path = answer.text.endsWith("\n") ? answer.text.slice(0, -1) : answer.text;
            if (code === 0 && path !== "")
                root.picked(path);
            else if (code !== 0 && code !== 1)
                console.warn(`network: the CA file chooser (zenity) failed (${code})`);
        }

        stdout: StdioCollector {
            id: answer
        }
        // Read and dropped: what zenity writes never goes to the log
        stderr: StdioCollector {}
    }
}

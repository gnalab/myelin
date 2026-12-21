// The Runner (lib/Runner.qml) itself: asserts, waitFor, hold, find, piece,
// run, and DONE. MODE=hang: a step that waits past the shell's timeout
// (runqml must stop it and report no DONE), and a tool started that runs on
// (stop must end it too).
import QtQuick
import Quickshell
import Quickshell.Io

import qs.testlib

ShellRoot {
    id: root

    property int ticks: 0
    property var last: null
    readonly property string mode: Quickshell.env("MODE") ?? ""

    Item {
        id: tree

        Item {
            objectName: "leaf"
            property int depth: 2
        }

        // Stub pieces: two of kind Stub (one inside the other), and one of
        // another kind named like the inner one
        Item {
            objectName: "a"
            readonly property string piece: "Stub"

            Item {
                objectName: "b"
                readonly property string piece: "Stub"
            }
        }

        Item {
            objectName: "b"
            readonly property string piece: "Other"
        }
    }

    Timer {
        interval: 20
        running: true
        repeat: true
        onTriggered: root.ticks++
    }

    Process {
        running: root.mode === "hang"
        command: ["sleep", "600"]
    }

    IpcHandler {
        target: "probe"

        function ping(): string {
            return "pong";
        }
    }

    Runner {
        id: t

        prefix: "runner: "
        steps: root.mode === "hang" ? [() => t.waitFor(() => false, 600000, "nothing")] : [
            () => {
                t.ok("ok", true);
                t.check("check", {a: [1, 2]}, {a: [1, 2]});
                t.check("find by objectName", t.find(tree, "leaf")?.depth, 2);
                t.check("find by test", t.findAll(tree, x => x.depth === 2).length, 1);
                t.check("pieces by kind", t.pieces(tree, "Stub").map(x => x.objectName), ["a", "b"]);
                t.check("piece by kind and name", [t.piece(tree, "Stub", "b")?.piece, t.piece(tree, "Stub", "b")?.parent.objectName], ["Stub", "a"]);
                t.check("no piece of a missing name", t.piece(tree, "Stub", "c"), null);
                return t.waitFor(() => root.ticks >= 3, 5000, "three ticks");
            },
            () => {
                t.ok("waitFor waited", root.ticks >= 3, root.ticks);
                root.ticks = 0;
                return t.hold(200);
            },
            () => {
                t.ok("hold held", root.ticks >= 5, root.ticks);
                root.last = t.run("printf 'out'; printf 'err' >&2; exit 3");
                return t.waitFor(() => root.last.done, 5000, "the command");
            },
            () => {
                t.check("run", [root.last.code, root.last.out, root.last.err], [3, "out", "err"]);
            }
        ]
    }
}

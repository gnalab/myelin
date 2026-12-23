pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services
import qs.theme

// The session lock (ext-session-lock): one LockContent surface per monitor while Lock.wanted; the face only
// on `mainOutput` ("" = the first screen). Every change of the real lock is reported back (Lock.report).
// Quickshell 0.3.2 signals the end of a lock only through secureStateChanged, while the lock object still
// exists, so the report reads the state a moment later.
// Hot reload: the new WlSessionLock keeps the old one's lock only if its own `locked` is already true when
// it reloads; with false it unlocks. So the wish lives in a PersistentProperties declared before it
// (children reload in order, matched by position: keep this file shell.qml's first child and the order
// below). The Lock singleton reloads after the root tree, too late to hold it.
Scope {
    id: root

    property string mainOutput: ""
    // Read at start, so no lock frame waits for the name
    readonly property string userName: Account.name
    // The curtains are up: while PAM checks, and after the unlock until their fade has run
    property bool leaving: false

    // Kept across a reload
    PersistentProperties {
        id: wish

        reloadableId: "lockWish"

        property bool locked: false
    }

    WlSessionLock {
        id: session

        locked: wish.locked
        onLockStateChanged: Qt.callLater(root.report)
        onSecureStateChanged: Qt.callLater(root.report)

        // Nothing in here may fail to load: a surface that can't be created ends the lock ("Aborting lock")
        WlSessionLockSurface {
            id: surface

            // Shows before the first frame
            color: Theme.ground

            LockContent {
                anchors.fill: parent
                // qmllint disable missing-property
                output: surface.screen ? surface.screen.name : ""
                // qmllint enable missing-property
                main: root.isMain(output)
            }
        }
    }

    // Reloaded after the session lock above: only now does `session` show the lock it took over
    PersistentProperties {
        reloadableId: "lockReport"

        onLoaded: {
            if (wish.locked)
                Lock.adopt();
            root.report();
        }
    }

    function report(): void {
        Lock.report(session.locked, session.secure);
    }

    function isMain(output: string): bool {
        return mainOutput !== "" ? output === mainOutput : output === (Quickshell.screens[0]?.name ?? "");
    }

    // Taking or dropping the lock happens within the assignment, so the report right after it is the real
    // outcome (an acquire failure sends no signal at all)
    Connections {
        target: Lock

        function onWantedChanged(): void {
            // The unlock: the curtains (up since the check) fade from here
            if (!Lock.wanted && Lock.active && root.leaving)
                leaveEnd.restart();
            wish.locked = Lock.wanted;
            root.report();
        }
    }

    // While PAM checks (and while an accepted password waits for a secure lock) a LeaveCurtain per monitor,
    // a still copy of the lock, is up under it, so it is on screen when PAM accepts; after the unlock it
    // fades out. A check that ends without an unlock, or a lost lock, takes the curtains down at once:
    // nothing fades over a desktop that was never unlocked. Everything below comes after lockReport (a
    // reload matches children by position).
    Connections {
        target: Lock

        function onStateChanged(): void {
            if (Lock.active && Lock.state === "verifying") {
                leaveEnd.stop();
                root.leaving = true;
            } else if (!leaveEnd.running) {
                root.leaving = false;
            }
        }
    }

    Timer {
        id: leaveEnd

        interval: Theme.lockLeaveFade
        onTriggered: root.leaving = false
    }

    Variants {
        model: root.leaving ? Quickshell.screens : []

        LeaveCurtain {
            required property var modelData

            screen: modelData
            main: root.isMain(modelData.name)
        }
    }
}

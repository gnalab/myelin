// The lock screen (lock/LockScreen.qml) over FakeSessionLock (fakes/qml:
// the copy's session lock; FakeCtl says when it turns secure and ends it),
// the real Lock service, PAM through the test services of $PAMDIR: the
// leave (accepted: the curtains come up under the lock, the unlock waits for
// the fill, the curtains go after their fade), a lock() during the fill,
// the unlock that waits for secure, the lock the compositor ends (the wish
// follows, one retry locks again).
import QtQuick
import Quickshell

import qs.lock
import qs.services
import qs.testlib
import qs.theme

ShellRoot {
    id: root

    LockScreen {
        id: lockScreen

        mainOutput: ""
    }

    readonly property string pamDir: Quickshell.env("PAMDIR") ?? ""
    property var seen: []
    property real successAt: 0
    property real unlockAt: 0
    // lockScreen.leaving when the lock ended; at the success
    property bool leavingAtUnlock: false
    property bool leavingAtSuccess: false
    // Set before a submit: locks again a moment into the success
    property bool relockOnSuccess: false

    Connections {
        target: Lock

        function onStateChanged(): void {
            root.seen = root.seen.concat([Lock.state]);
            if (Lock.state !== "success")
                return;
            root.successAt = Date.now();
            Qt.callLater(() => {
                root.leavingAtSuccess = Lock.active && lockScreen.leaving;
                if (root.relockOnSuccess) {
                    root.relockOnSuccess = false;
                    Lock.lock();
                }
            });
        }
        function onActiveChanged(): void {
            if (Lock.active)
                return;
            root.unlockAt = Date.now();
            root.leavingAtUnlock = lockScreen.leaving;
        }
    }

    function st(): var {
        return {
            state: Lock.state,
            prompt: Lock.prompt,
            wanted: Lock.wanted,
            active: Lock.active,
            secure: Lock.secure,
            pending: Lock.unlockPending,
            leaving: lockScreen.leaving,
            delay: Lock.leaveDelay
        };
    }
    function typeAndSubmit(): void {
        root.seen = [];
        Lock.wake();
        Lock.input("hunter2Secret");
        Lock.submit();
    }

    Runner {
        id: t

        prefix: "flow: "
        steps: [
            () => {
                Settings.load(JSON.stringify({
                    lock: {
                        pam: {
                            directory: root.pamDir,
                            service: "ok"
                        }
                    }
                }));
                FakeCtl.secureDelay = 0;
                Lock.lock();
                return t.waitFor(() => Lock.active && Lock.secure, 5000, "the lock, secure");
            },
            () => {
                t.ok("leaveDelay is the lock screen's fill", Lock.leaveDelay === Theme.lockLeaveFill && Lock.leaveDelay > 0, root.st());
                t.ok("no curtain while locked", !lockScreen.leaving, root.st());
                root.typeAndSubmit();
                return t.waitFor(() => !Lock.active, 10000, "the unlock");
            },
            () => {
                t.ok("success: the curtains came up under the lock", root.leavingAtSuccess, root.st());
                t.ok("unlocked after the fill", root.unlockAt - root.successAt >= Theme.lockLeaveFill - 20, [root.unlockAt - root.successAt, root.st()]);
                t.ok("the curtains there when the lock ended", root.leavingAtUnlock, root.st());
                return t.waitFor(() => !lockScreen.leaving, 5000, "the curtains' end");
            },
            // lock() during the fill
            () => {
                Lock.lock();
                return t.waitFor(() => Lock.active && Lock.secure, 5000, "the lock, secure");
            },
            () => {
                root.relockOnSuccess = true;
                root.typeAndSubmit();
                return t.waitFor(() => root.seen.includes("success"), 10000, "the success");
            },
            () => t.hold(Theme.lockLeaveFill + 300),
            () => t.ok("lock() during the fill: locked, the prompt, no curtain", Lock.active && Lock.wanted && Lock.state !== "success" && Lock.prompt && !lockScreen.leaving, root.st()),
            // Accepted before secure: the unlock waits, the curtains are up
            () => {
                Lock.wanted = false;
                return t.waitFor(() => !Lock.active, 5000, "the test's unlock");
            },
            () => {
                FakeCtl.secureDelay = -1;
                Lock.lock();
                return t.waitFor(() => Lock.active, 5000, "the lock");
            },
            () => {
                t.ok("not secure yet: locked", Lock.active && !Lock.secure, root.st());
                root.typeAndSubmit();
                return t.waitFor(() => Lock.unlockPending, 10000, "the pending unlock");
            },
            () => t.hold(300),
            () => {
                t.ok("success before secure: pending, still locked, the curtains up", Lock.active && Lock.unlockPending && Lock.state === "success" && lockScreen.leaving, root.st());
                FakeCtl.secureNow();
                return t.waitFor(() => !Lock.active, 5000, "the unlock");
            },
            () => {
                t.ok("secure: the pending unlock went", !Lock.active && !Lock.wanted, root.st());
                return t.waitFor(() => !lockScreen.leaving, 5000, "the curtains' end");
            },
            // The compositor ends the lock: the wish follows, one retry
            // a second later locks again
            () => {
                FakeCtl.secureDelay = 0;
                Lock.lock();
                return t.waitFor(() => Lock.active && Lock.secure, 5000, "the lock, secure");
            },
            () => {
                FakeCtl.end();
                return t.waitFor(() => !Lock.active, 5000, "the end");
            },
            () => {
                t.ok("ended: the wish follows", !Lock.wanted, root.st());
                return t.waitFor(() => Lock.active && Lock.wanted, 5000, "the retry");
            },
            () => {
                t.ok("ended: retried, locked", Lock.active && Lock.wanted, root.st());
                return t.waitFor(() => Lock.secure, 5000, "secure");
            },
            () => {
                Lock.wanted = false;
                return t.waitFor(() => !Lock.active, 5000, "the test's unlock");
            }
        ]
    }
}

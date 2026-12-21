// The lock screen (lock/LockScreen.qml) over FakeSessionLock (fakes/qml:
// the copy's session lock; FakeCtl says when it turns secure and ends it),
// the real Lock service, PAM through the test services of $PAMDIR: the
// leave (the curtains come up under the lock while PAM checks, the unlock
// waits for nothing, the curtains go after their fade), a wrong password and
// Escape taking the curtains down, the unlock that waits for secure, the lock
// lost while it waits (the curtains go at once), the lock the compositor
// ends (the wish follows, the retry locks again).
import QtQuick
import Quickshell

import qs.lock
import qs.services
import qs.testlib

ShellRoot {
    id: root

    LockScreen {
        id: lockScreen

        mainOutput: ""
    }

    readonly property string pamDir: Quickshell.env("PAMDIR") ?? ""
    property var seen: []
    // lockScreen.leaving when the lock ended; the curtains came up while
    // the lock was held and PAM checked
    property bool leavingAtUnlock: false
    property bool leavingAtCheck: false

    Connections {
        target: Lock

        function onStateChanged(): void {
            root.seen = root.seen.concat([Lock.state]);
        }
        function onActiveChanged(): void {
            if (!Lock.active)
                root.leavingAtUnlock = lockScreen.leaving;
        }
    }

    // (on the curtains' change: the order of two handlers of one Lock
    // signal is not fixed)
    Connections {
        target: lockScreen

        function onLeavingChanged(): void {
            if (lockScreen.leaving && Lock.active && Lock.state === "verifying")
                root.leavingAtCheck = true;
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
    function service(name: string): void {
        Settings.load(JSON.stringify({
            lock: {
                pam: {
                    directory: root.pamDir,
                    service: name
                }
            }
        }));
    }
    function typeAndSubmit(): void {
        root.seen = [];
        root.leavingAtCheck = false;
        root.leavingAtUnlock = false;
        Lock.wake();
        Lock.input("hunter2Secret");
        Lock.submit();
    }

    Runner {
        id: t

        prefix: "flow: "
        steps: [
            () => {
                root.service("ok");
                FakeCtl.secureDelay = 0;
                Lock.lock();
                return t.waitFor(() => Lock.active && Lock.secure, 5000, "the lock, secure");
            },
            () => {
                t.ok("no leave delay: the lock screen sets none", Lock.leaveDelay === 0, root.st());
                t.ok("no curtain while locked", !lockScreen.leaving, root.st());
                root.typeAndSubmit();
                return t.waitFor(() => !Lock.active, 10000, "the unlock");
            },
            () => {
                t.ok("checking: the curtains came up under the lock", root.leavingAtCheck, root.st());
                t.ok("accepted: unlocked at once, no success state", !root.seen.includes("success"), [root.seen, root.st()]);
                t.ok("the curtains there when the lock ended", root.leavingAtUnlock, root.st());
                return t.waitFor(() => !lockScreen.leaving, 5000, "the curtains' end");
            },
            // A wrong password: the curtains up for the check, down with it
            () => {
                root.service("no");
                Lock.lock();
                return t.waitFor(() => Lock.active && Lock.secure, 5000, "the lock, secure");
            },
            () => {
                root.typeAndSubmit();
                return t.waitFor(() => Lock.state === "wrong", 10000, "the rejection");
            },
            () => {
                t.ok("wrong: the curtains came up for the check", root.leavingAtCheck, root.st());
                t.ok("wrong: locked, the curtains down", Lock.active && Lock.wanted && !lockScreen.leaving, root.st());
                root.service("ok");
            },
            // Escape while an accepted password waits: nothing unlocks, the
            // curtains go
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
                root.typeAndSubmit();
                return t.waitFor(() => Lock.unlockPending, 10000, "the pending unlock");
            },
            () => {
                t.ok("pending: the curtains up", lockScreen.leaving, root.st());
                Lock.clear();
                FakeCtl.secureNow();
                return t.hold(300);
            },
            () => t.ok("Escape while pending: locked, the curtains down", Lock.active && Lock.wanted && !Lock.unlockPending && !lockScreen.leaving, root.st()),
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
                t.ok("accepted before secure: pending, still locked, the curtains up", Lock.active && Lock.unlockPending && Lock.state === "verifying" && lockScreen.leaving, root.st());
                FakeCtl.secureNow();
                return t.waitFor(() => !Lock.active, 5000, "the unlock");
            },
            () => {
                t.ok("secure: the pending unlock went", !Lock.active && !Lock.wanted, root.st());
                t.ok("secure: the curtains there when the lock ended", root.leavingAtUnlock, root.st());
                return t.waitFor(() => !lockScreen.leaving, 5000, "the curtains' end");
            },
            // The lock lost while an accepted password waits: nothing
            // unlocks, the curtains go at once (no fade over the desktop)
            () => {
                FakeCtl.secureDelay = -1;
                Lock.lock();
                return t.waitFor(() => Lock.active, 5000, "the lock");
            },
            () => {
                root.typeAndSubmit();
                return t.waitFor(() => Lock.unlockPending, 10000, "the pending unlock");
            },
            () => {
                t.ok("pending, to be lost: the curtains up", lockScreen.leaving, root.st());
                FakeCtl.end();
                return t.waitFor(() => !Lock.active, 5000, "the end");
            },
            () => {
                t.ok("lost while pending: the curtains gone with the lock", !root.leavingAtUnlock && !lockScreen.leaving, root.st());
                t.ok("lost while pending: cancelled, the retry to come", !Lock.unlockPending && !Lock.wanted, root.st());
                return t.waitFor(() => Lock.active && Lock.wanted, 5000, "the retry");
            },
            () => {
                FakeCtl.secureNow();
                return t.waitFor(() => Lock.secure, 5000, "secure");
            },
            () => {
                t.ok("lost while pending: locked again, nothing unlocked it", Lock.active && Lock.wanted && !lockScreen.leaving, root.st());
                Lock.wanted = false;
                return t.waitFor(() => !Lock.active, 5000, "the test's unlock");
            },
            // The compositor ends the lock: the wish follows, the retry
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

// The Lock service gives up a check PAM never answers (lock.checkTimeout),
// as service.qml runs it (a reported fake lock, the test PAM services of
// $PAMDIR): "hang" asks for the password, then says nothing. With 1 s the
// check ends after a second: the prompt says so, still locked, nothing
// unlocks later; the next Enter starts a new check (it ends the same way);
// with "ok" the next one unlocks. With 0 it waits as long as PAM takes
// (Escape ends it). The default is 15 s. A check given up that would have
// accepted later ("slow": 2 s) unlocks nothing then. A check ends with
// the input when the lock is lost (the retry's prompt takes a new one) and
// when the system goes to sleep (a "slow" check would accept after it).
import QtQuick
import Quickshell

import qs.services
import qs.testlib

ShellRoot {
    id: root

    readonly property string pamDir: Quickshell.env("PAMDIR") ?? ""
    readonly property string gaveUp: "Couldn't check the password, try again"
    property real at: 0
    property real tookMs: 0
    property var seen: []

    Connections {
        target: Lock

        function onWantedChanged(): void {
            Lock.report(Lock.wanted, true);
        }
        function onStateChanged(): void {
            root.seen = root.seen.concat([Lock.state]);
        }
        function onMessageChanged(): void {
            if (Lock.message === root.gaveUp)
                root.tookMs = Date.now() - root.at;
        }
    }

    function service(name: string, timeout: var): void {
        const lock = {
            pam: {
                directory: pamDir,
                service: name
            }
        };
        if (timeout !== undefined)
            lock.checkTimeout = timeout;
        Settings.load(JSON.stringify({
            lock: lock
        }));
    }
    function st(): var {
        return {
            state: Lock.state,
            prompt: Lock.prompt,
            length: Lock.length,
            checking: Lock.checking,
            wanted: Lock.wanted,
            active: Lock.active,
            message: Lock.message,
            error: Lock.messageIsError
        };
    }
    function locked(): bool {
        return Lock.wanted && Lock.active;
    }
    function typeAndSubmit(): void {
        root.seen = [];
        root.tookMs = 0;
        root.at = Date.now();
        Lock.wake();
        Lock.input("hunter2Secret");
        Lock.submit();
    }

    Runner {
        id: t

        prefix: "giveup: "
        steps: [
            () => {
                root.service("hang");
                t.check("lock.checkTimeout: 15 by default", Lock.checkTimeout, 15);
                root.service("hang", 1);
                Lock.lock();
                root.typeAndSubmit();
                t.ok("hang: verifying", Lock.state === "verifying" && root.locked(), root.st());
                return t.waitFor(() => Lock.message === root.gaveUp, 10000, "the check given up");
            },
            () => {
                t.ok("given up after lock.checkTimeout (1 s)", root.tookMs >= 950, root.tookMs);
                t.ok("given up: still locked, the prompt up, an error, nothing checking", root.locked() && Lock.prompt && Lock.messageIsError && Lock.state === "idle" && Lock.checking === 0, root.st());
                return t.hold(1500);
            },
            () => {
                t.ok("given up: still locked later, nothing else happened", root.locked() && Lock.message === root.gaveUp && root.seen.join(",") === "typing,verifying,idle", [root.seen, root.st()]);
                // The next Enter: a new check (the same service: it hangs
                // again and is given up again)
                root.typeAndSubmit();
                t.ok("again: a new check, the message gone", Lock.state === "verifying" && Lock.message === "", root.st());
                return t.waitFor(() => Lock.message === root.gaveUp, 10000, "the check given up");
            },
            () => {
                t.ok("again: given up, still locked", root.locked() && root.tookMs >= 950, [root.tookMs, root.st()]);
                // A working service: the next Enter unlocks
                root.service("ok", 1);
                root.typeAndSubmit();
                return t.waitFor(() => !Lock.wanted, 10000, "the unlock");
            },
            () => t.ok("ok after a give-up: unlocked", !Lock.active && Lock.message === "", root.st()),
            // 0: no give-up
            () => {
                root.service("hang", 0);
                Lock.lock();
                root.typeAndSubmit();
                return t.hold(2500);
            },
            () => {
                t.ok("0: still checking after 2.5 s, no message, locked", Lock.state === "verifying" && Lock.message === "" && root.locked(), root.st());
                Lock.clear();
                t.ok("0: Escape ends the check, still locked", Lock.state === "cleared" && root.locked(), root.st());
                // (the hang script ends within a second of its PAM process)
                return t.hold(1500);
            },
            () => {
                t.ok("0: still locked", root.locked(), root.st());
                // Given up, though it would have accepted a second later
                root.service("slow", 1);
                root.typeAndSubmit();
                return t.waitFor(() => Lock.message === root.gaveUp, 10000, "the check given up");
            },
            () => t.hold(1500),
            () => {
                t.ok("slow given up: no unlock when it would have accepted", root.locked() && Lock.message === root.gaveUp && !root.seen.includes("success"), [root.seen, root.st()]);
                // The lock lost while a check hangs: the retry's prompt
                // starts a new check
                root.service("hang", 0);
                root.typeAndSubmit();
                t.ok("lost: verifying", Lock.state === "verifying", root.st());
                Lock.report(false, false);
                return t.waitFor(() => root.locked(), 5000, "the retry");
            },
            () => {
                t.ok("lost: retried, at rest, nothing checking", Lock.state === "idle" && Lock.checking === 0, root.st());
                root.service("ok", 0);
                root.typeAndSubmit();
                t.ok("lost: the next Enter checks anew", Lock.state === "verifying", root.st());
                return t.waitFor(() => !Lock.wanted, 10000, "the unlock");
            },
            () => {
                t.ok("lost: the new check unlocked", !Lock.active, root.st());
                // The system sleeps while a check runs that would accept:
                // it ends, nothing unlocks after the wake-up
                root.service("slow", 0);
                Lock.lock();
                root.typeAndSubmit();
                Lock.sleeping(true);
                t.ok("sleep: the check ended, locked", Lock.state !== "verifying" && root.locked(), root.st());
                Lock.sleeping(false);
                return t.hold(3000);
            },
            () => t.ok("sleep: still locked after the check's time", root.locked() && !root.seen.includes("success"), [root.seen, root.st()])
        ]
    }
}

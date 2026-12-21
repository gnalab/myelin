// The Lock service (services/Lock.qml) on its own: the real singleton, a
// stand-in for LockScreen that reports the wish back as the real lock
// (report(wanted, secureNow): `secureNow` false is a compositor that hasn't
// covered every output yet; `refuse` a compositor that refuses the lock),
// PAM through the test services of $PAMDIR (fakes/pam.sh), a notifications
// provider that keeps what Lock posts. Its rest timer runs 400 ms in this
// copy (test.sh), the retry after a second loss 500 ms (not 5 s), the
// check's give-up (lock.checkTimeout) 1 s where a step sets it. Never prints
// the buffer or the password; ARGV gets every process's arguments and
// environment while a check runs (test.sh looks for the password in it).
import QtQuick
import Quickshell

import qs.services
import qs.testlib

ShellRoot {
    id: root

    readonly property string pamDir: Quickshell.env("PAMDIR") ?? ""
    readonly property string secret: "hunter2Secret"
    property bool secureNow: true
    // Lock.state's changes since the last clear
    property var seen: []
    property real successAt: 0
    property real unlockAt: 0
    // Run (once, a moment later) when the state turns "success"
    property var onSuccess: null
    property real at: 0
    // Locks the compositor refuses before it takes one (-1: every one)
    property int refuse: 0
    // When the wish turned on (each a try to take the lock)
    property var tries: []
    // The summaries of what Lock posted (Bus.notify)
    property var posts: []

    Connections {
        target: Lock

        function onWantedChanged(): void {
            if (Lock.wanted)
                root.tries = root.tries.concat([Date.now()]);
            if (Lock.wanted && root.refuse !== 0) {
                if (root.refuse > 0)
                    root.refuse--;
                // Refused: the lock never comes
                Lock.report(false, false);
                return;
            }
            Lock.report(Lock.wanted, root.secureNow);
        }
        function onActiveChanged(): void {
            if (!Lock.active)
                root.unlockAt = Date.now();
        }
        function onStateChanged(): void {
            root.seen = root.seen.concat([Lock.state]);
            if (Lock.state !== "success")
                return;
            root.successAt = Date.now();
            const fn = root.onSuccess;
            root.onSuccess = null;
            // (after the change has run its course: Lock starts the leave
            // delay after it sets the state)
            if (fn)
                Qt.callLater(fn);
        }
    }

    // lock.pam's service `name` in $PAMDIR, lock.checkTimeout `timeout`
    // (undefined: the default)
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
            secure: Lock.secure,
            pending: Lock.unlockPending,
            message: Lock.message
        };
    }
    function locked(): bool {
        return Lock.wanted && Lock.active;
    }
    // The ms between the tries
    function gaps(): var {
        return root.tries.slice(1).map((x, i) => x - root.tries[i]);
    }
    // Locked anew by a compositor that refuses `n` locks first
    function refused(n: int): void {
        root.posts = [];
        root.refuse = n;
        root.tries = [];
        root.relock(true);
    }

    NotifySink {
        id: sink

        function post(d: var): void {
            root.posts = root.posts.concat([d.summary]);
        }

        Component.onCompleted: Bus.notifications = sink
    }
    function typeAndSubmit(): void {
        Lock.wake();
        Lock.input(root.secret);
        Lock.submit();
    }
    // Unlocked by the test (not by Lock), then locked anew: a fresh start
    // for a case
    function relock(secure: bool): void {
        root.secureNow = secure;
        Lock.wanted = false;
        root.seen = [];
        Lock.lock();
    }

    Runner {
        id: t

        prefix: "service: "
        steps: [
            // Locked, at rest; a wrong password
            () => {
                Lock.leaveDelay = 300;
                root.service("no");
                Lock.lock();
                t.ok("lock: locked, at rest", root.locked() && !Lock.prompt && Lock.state === "idle", root.st());
                Lock.wake();
                t.ok("wake: the prompt", Lock.prompt, root.st());
                Lock.input(root.secret);
                t.ok("input: its length, typing", Lock.length === 13 && Lock.state === "typing", root.st());
                Lock.submit();
                t.ok("submit: verifying, 13 checking, the buffer empty", Lock.state === "verifying" && Lock.checking === 13 && Lock.length === 0, root.st());
                Lock.input("zz");
                t.ok("input while verifying: ignored", Lock.length === 0, root.st());
                return t.waitFor(() => Lock.state === "idle" && root.seen.includes("wrong"), 10000, "the wrong password shown, then idle");
            },
            () => t.ok("pam_deny: wrong, then idle; the buffer empty; still locked", root.seen.join(",") === "typing,verifying,wrong,idle" && Lock.length === 0 && root.locked(), [root.seen, root.st()]),
            // The rest timer (400 ms here) clears what was typed
            () => {
                Lock.input("abc");
                t.ok("input after wrong: typing, the prompt", Lock.state === "typing" && Lock.length === 3 && Lock.prompt, root.st());
                return t.waitFor(() => !Lock.prompt, 5000, "the rest");
            },
            () => {
                t.ok("rest: the buffer cleared, idle, still locked", Lock.length === 0 && Lock.state === "idle" && root.locked(), root.st());
                Lock.input("a");
                t.ok("input wakes (dead keys, compose)", Lock.prompt, root.st());
                Lock.input("");
            },
            // A slow check (pam_exec sleep 2): the rest waits for it; every
            // process's arguments and environment while it runs
            () => {
                root.service("slow");
                root.at = Date.now();
                root.typeAndSubmit();
                t.ok("slow: verifying", Lock.state === "verifying", root.st());
                // (one cat for all: a fork per process takes seconds when
                // the machine holds thousands of zombies)
                root.argv = t.run(`cat /proc/[0-9]*/cmdline /proc/[0-9]*/environ 2> /dev/null | tr '\\0' '\\n' > "$ARGV"; true`);
                return t.hold(1000);
            },
            () => {
                t.ok("rest while verifying: the prompt kept", Lock.prompt && Lock.state === "verifying", root.st());
                return t.waitFor(() => !Lock.wanted && root.argv.done, 15000, "the slow check's unlock");
            },
            () => t.ok("slow: accepted (success), unlocked after the delay, input reset", root.successAt > root.at && !Lock.active && Lock.state === "idle" && !Lock.prompt && Lock.length === 0, root.st()),
            // The leave delay: no input, Escape and Enter do nothing, then
            // the unlock
            () => {
                root.service("ok");
                root.relock(true);
                root.onSuccess = () => {
                    t.ok("ok: success, still locked a moment later", root.locked(), root.st());
                    Lock.clear();
                    t.ok("Escape during success: nothing", Lock.state === "success", root.st());
                    Lock.input("q");
                    t.ok("input during success: ignored", Lock.length === 0 && Lock.state === "success", root.st());
                    Lock.submit();
                    t.ok("Enter during success: nothing", Lock.state === "success", root.st());
                };
                root.successAt = 0;
                root.typeAndSubmit();
                return t.waitFor(() => !Lock.wanted, 10000, "the unlock");
            },
            () => t.ok("ok: unlocked after leaveDelay", root.successAt > 0 && !Lock.active && root.unlockAt - root.successAt >= 280, [root.unlockAt - root.successAt, root.st()]),
            // lock() during the delay: back to the prompt, locked
            () => {
                root.relock(true);
                root.onSuccess = () => {
                    Lock.lock();
                    t.ok("lock() during the delay: the prompt, locked, the buffer empty", Lock.state !== "success" && Lock.prompt && root.locked() && Lock.length === 0, root.st());
                };
                root.typeAndSubmit();
                return t.waitFor(() => root.seen.includes("success"), 10000, "the success");
            },
            () => t.hold(700),
            () => t.ok("lock() during the delay: still locked after it", root.locked() && Lock.state !== "success", root.st()),
            // Accepted before the lock is secure: the unlock waits for it
            () => {
                root.relock(false);
                t.ok("not secure: locked", Lock.active && !Lock.secure, root.st());
                root.typeAndSubmit();
                return t.waitFor(() => Lock.unlockPending, 10000, "the pending unlock");
            },
            () => {
                t.ok("not secure: the unlock waits (pending), still locked", root.locked(), root.st());
                Lock.report(true, true);
                t.ok("secure: the pending unlock goes", !Lock.wanted, root.st());
            },
            // lock() while it waits cancels it
            () => {
                root.relock(false);
                root.typeAndSubmit();
                return t.waitFor(() => Lock.unlockPending, 10000, "the pending unlock");
            },
            () => {
                Lock.lock();
                t.ok("lock() while pending: cancelled, the prompt", !Lock.unlockPending && Lock.prompt && Lock.state !== "success", root.st());
                Lock.report(true, true);
                t.ok("secure after the cancel: still locked", root.locked(), root.st());
                return t.hold(500);
            },
            () => t.ok("secure after the cancel: still locked later", root.locked() && !Lock.unlockPending, root.st()),
            // The system goes to sleep during the leave delay (secure):
            // cancelled, locked after the delay
            () => {
                root.relock(true);
                root.onSuccess = () => {
                    Lock.sleeping(true);
                    t.ok("sleep during success: cancelled, locked", Lock.state !== "success" && !Lock.unlockPending && root.locked(), root.st());
                };
                root.typeAndSubmit();
                return t.waitFor(() => root.seen.includes("success"), 10000, "the success");
            },
            () => t.hold(700),
            () => {
                t.ok("sleep during success: still locked after the delay", root.locked() && Lock.state !== "success", root.st());
                Lock.sleeping(false);
            },
            // ... before secure: the success and the unlock that would wait
            // for secure, both cancelled
            () => {
                root.relock(false);
                root.onSuccess = () => {
                    Lock.sleeping(true);
                    t.ok("sleep during success before secure: cancelled", Lock.state !== "success" && !Lock.unlockPending && Lock.wanted, root.st());
                };
                root.typeAndSubmit();
                return t.waitFor(() => root.seen.includes("success"), 10000, "the success");
            },
            () => t.hold(700),
            () => {
                Lock.report(true, true);
                t.ok("secure after that sleep: still locked", root.locked() && Lock.secure && !Lock.unlockPending, root.st());
                Lock.sleeping(false);
            },
            // ... while the unlock waits for secure
            () => {
                root.relock(false);
                root.typeAndSubmit();
                return t.waitFor(() => Lock.unlockPending, 10000, "the pending unlock");
            },
            () => {
                Lock.sleeping(true);
                t.ok("sleep while pending: cancelled", !Lock.unlockPending && Lock.state !== "success" && Lock.wanted, root.st());
                Lock.report(true, true);
                t.ok("secure after that sleep: still locked", root.locked(), root.st());
                Lock.sleeping(false);
            },
            // The compositor ends the lock during the delay: nothing
            // unlocks, the retry locks again
            () => {
                root.relock(true);
                root.onSuccess = () => {
                    Lock.report(false, false);
                    t.ok("lock lost during success: cancelled, not wanted until the retry", Lock.state !== "success" && !Lock.unlockPending && !Lock.wanted, root.st());
                };
                root.typeAndSubmit();
                return t.waitFor(() => root.seen.includes("success") && !Lock.wanted, 10000, "the lock lost");
            },
            () => t.waitFor(() => root.locked(), 5000, "the retry"),
            () => {
                t.ok("lock lost during success: retried, locked", root.locked() && Lock.state !== "success", root.st());
                return t.hold(700);
            },
            () => t.ok("lock lost during success: still locked after the delay", root.locked() && Lock.state !== "success", root.st()),
            // ... and at rest: the retry locks again
            () => {
                Lock.report(false, false);
                return t.waitFor(() => root.locked(), 5000, "the retry");
            },
            () => t.ok("lock lost at rest: retried, locked", root.locked(), root.st()),
            // A compositor that refuses the lock 3 times: tried again a
            // second after the first refusal, then every 500 ms here (5 s),
            // locked in the end; one notification, at the second refusal
            () => {
                root.refused(3);
                t.ok("refused: not locked, not wanted until the retry", !Lock.active && !Lock.wanted && Lock.losses === 1 && root.posts.length === 0, root.st());
                return t.waitFor(() => root.locked() && Lock.secure, 10000, "the lock after 3 refusals");
            },
            () => {
                t.ok("refused 3 times: locked in the end, the streak ended", root.locked() && Lock.secure && Lock.losses === 0 && root.tries.length === 4, [root.tries.length, root.st()]);
                t.check("refused 3 times: one notification", JSON.stringify(root.posts), JSON.stringify(["Couldn't lock the screen"]));
                const g = root.gaps();
                t.ok("refused: a second after the first refusal, 500 ms after each later one", g[0] >= 900 && g[1] >= 450 && g[2] >= 450, g);
                return t.hold(1200);
            },
            () => t.ok("refused 3 times: still locked, no try since", root.locked() && Lock.state === "idle" && root.tries.length === 4, [root.tries.length, root.st()]),
            // Refused once: the retry locks, nothing posted
            () => {
                root.refused(1);
                return t.waitFor(() => root.locked() && Lock.secure, 5000, "the lock after 1 refusal");
            },
            () => t.ok("refused once: locked, no notification", root.locked() && root.posts.length === 0, [root.posts, root.st()]),
            // Refused forever: tries on (no busy loop), one notification,
            // nothing to check a password against; unlock() ends the tries
            () => {
                root.refused(-1);
                root.typeAndSubmit();
                t.ok("refused: Enter checks nothing (not locked)", Lock.state !== "verifying" && Lock.checking === 0, root.st());
                return t.hold(2600);
            },
            () => {
                const n = root.tries.length;
                t.ok("refused forever: tried on, every 500 ms at most", n >= 3 && n <= 6, [n, root.gaps()]);
                t.check("refused forever: one notification", root.posts.length, 1);
                t.ok("refused forever: never locked, no unlock waiting", !Lock.active && !Lock.unlockPending && Lock.losses === n, root.st());
                Lock.unlock();
                root.tries = [];
                return t.hold(1200);
            },
            () => {
                t.ok("unlock() while lost: the tries end", root.tries.length === 0 && Lock.losses === 0 && !Lock.wanted, [root.tries.length, root.st()]);
                root.refuse = 0;
                Lock.lock();
                t.ok("lock() after: locked", root.locked(), root.st());
            },
            // leaveDelay 0: at once
            () => {
                Lock.leaveDelay = 0;
                root.successAt = 0;
                root.typeAndSubmit();
                return t.waitFor(() => !Lock.wanted, 10000, "the unlock");
            },
            () => t.ok("leaveDelay 0: unlocked, no success state", !Lock.active && root.successAt === 0, root.st()),
            // The lock lost during a check (slow: accepts after 2 s): the
            // check ends with it; its success can't end the tries
            () => {
                root.service("slow");
                root.refused(0);
                root.typeAndSubmit();
                return t.hold(1300);
            },
            () => {
                t.ok("lost during a check: verifying", Lock.state === "verifying", root.st());
                root.refuse = -1;
                root.tries = [];
                Lock.report(false, false);
                t.ok("lost during a check: the check ended", Lock.state !== "verifying" && Lock.checking === 0, root.st());
                return t.hold(2500);
            },
            () => {
                t.ok("lost during a check: still trying", root.tries.length >= 2 && Lock.losses >= 2 && !Lock.active, [root.tries.length, root.st()]);
                root.refuse = 0;
                return t.waitFor(() => root.locked() && Lock.secure, 5000, "the lock");
            },
            () => t.ok("lost during a check: locked in the end", root.locked() && Lock.state === "idle", root.st()),
            // The keyboard (the plugin, offscreen): no Caps Lock
            () => t.check("capsLock false offscreen", Lock.capsLock, false)
        ]
    }

    property var argv: null
}

//@ pragma StateDir $BASE/myelin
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
// Caps Lock from a fake LED ($MYELIN_SYSFS, lit at the start).
import QtQuick
import Quickshell

import qs.services
import qs.testlib

ShellRoot {
    id: root

    readonly property string pamDir: Quickshell.env("PAMDIR") ?? ""
    // The fake sysfs with the Caps Lock LED (fakes/sysfs.sh)
    readonly property string sysfs: Quickshell.env("MYELIN_SYSFS") ?? ""
    readonly property string secret: "hunter2Secret"
    property bool secureNow: true
    // Lock.state's changes since the last clear
    property var seen: []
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
        function onStateChanged(): void {
            root.seen = root.seen.concat([Lock.state]);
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
    // Sets the fake Caps Lock LED to `v`; waits for the write
    function led(v: string): var {
        const h = t.run(`echo ${v} > "${root.sysfs}/class/leds/input3::capslock/brightness"`);
        return t.waitFor(() => h.done && h.code === 0, 5000, "the LED written");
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
            () => t.ok("slow: accepted, unlocked, input reset", !Lock.active && Lock.state === "idle" && !Lock.prompt && Lock.length === 0, root.st()),
            // Accepted before the lock is secure: the unlock waits for it
            () => {
                root.service("ok");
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
                t.ok("lock() while pending: cancelled, the prompt", !Lock.unlockPending && Lock.prompt && Lock.state === "idle", root.st());
                Lock.report(true, true);
                t.ok("secure after the cancel: still locked", root.locked(), root.st());
                return t.hold(500);
            },
            () => t.ok("secure after the cancel: still locked later", root.locked() && !Lock.unlockPending, root.st()),
            // The system goes to sleep while the unlock waits for secure:
            // cancelled, locked
            () => {
                root.relock(false);
                root.typeAndSubmit();
                return t.waitFor(() => Lock.unlockPending, 10000, "the pending unlock");
            },
            () => {
                Lock.sleeping(true);
                t.ok("sleep while pending: cancelled", !Lock.unlockPending && Lock.state === "idle" && Lock.wanted, root.st());
                Lock.report(true, true);
                t.ok("secure after that sleep: still locked", root.locked(), root.st());
                Lock.sleeping(false);
            },
            // The compositor ends the lock while the unlock waits for secure:
            // cancelled at once, the retry locks again, nothing unlocks once
            // it is secure
            () => {
                root.relock(false);
                root.typeAndSubmit();
                return t.waitFor(() => Lock.unlockPending, 10000, "the pending unlock");
            },
            () => {
                Lock.report(false, false);
                t.ok("lock lost while pending: cancelled, not wanted until the retry", !Lock.unlockPending && Lock.state === "idle" && !Lock.wanted, root.st());
                return t.waitFor(() => root.locked(), 5000, "the retry");
            },
            () => {
                t.ok("lock lost while pending: retried, locked, no unlock waiting", root.locked() && !Lock.unlockPending, root.st());
                root.secureNow = true;
                Lock.report(true, true);
                return t.hold(500);
            },
            () => t.ok("lock lost while pending: still locked once secure", root.locked() && Lock.secure, root.st()),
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
            // Accepted: unlocked at once
            () => {
                root.typeAndSubmit();
                return t.waitFor(() => !Lock.wanted, 10000, "the unlock");
            },
            () => t.ok("ok: unlocked at once", !Lock.active && Lock.state === "idle", root.st()),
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
            // Caps Lock from the fake LED (lit by test.sh, so on since the
            // first lock): off once read again
            () => {
                t.ok("caps: on from the lit LED", Lock.capsLock, root.st());
                return root.led("0");
            },
            () => {
                Lock.readCapsLock();
                return t.waitFor(() => !Lock.capsLock, 5000, "Caps Lock read off");
            },
            // Read when the lock appears, at rest
            () => root.led("1"),
            () => {
                root.relock(true);
                return t.waitFor(() => Lock.capsLock, 5000, "Caps Lock read on the lock");
            },
            () => {
                t.ok("caps: on when the lock appeared, at rest", Lock.capsLock && !Lock.prompt && root.locked(), root.st());
                return root.led("0");
            },
            // ... and when the prompt wakes
            () => {
                Lock.wake();
                return t.waitFor(() => !Lock.capsLock, 5000, "Caps Lock read on the wake");
            },
            () => {
                t.ok("caps: off after the prompt woke", !Lock.capsLock && Lock.prompt, root.st());
                return root.led("1");
            },
            // No LED at all (a virtual keyboard): off
            () => {
                Lock.readCapsLock();
                return t.waitFor(() => Lock.capsLock, 5000, "Caps Lock read again");
            },
            () => {
                const h = t.run(`rm -r "${root.sysfs}/class/leds"`);
                return t.waitFor(() => h.done && h.code === 0, 5000, "the LED gone");
            },
            () => {
                Lock.readCapsLock();
                return t.waitFor(() => !Lock.capsLock, 5000, "no LED read");
            },
            () => t.ok("caps: off without an LED", !Lock.capsLock, root.st())
        ]
    }

    property var argv: null
}

pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Services.Pam

import Myelin.Logind

import qs.lib

// The lock screen's logic; shell/lock/ draws it. Locks on lock() (IPC, power
// view, idle), logind's Lock, before sleep, and at start when logind's
// LockedHint says the session was locked. Unlocks only when PAM accepts or
// logind sends Unlock (lock.logindUnlock), and only once the compositor
// confirmed the lock (earlier is a protocol error that kills the connection).
// Fails closed: nothing here unlocks on an error.
//
// The wish (`wanted`) and the real lock (`active`, `secure`, from
// LockScreen) are kept apart. A lock lost while wanted is taken again after
// 1 s, then every 5 s, never given up; the second loss in a row also posts a
// critical notification. A retry never unlocks and never skips the password.
//
// The password lives only in `buffer` (mirrored by each surface's hidden
// TextInput) and, between Enter and PAM's prompt, in `answer`; it is never
// logged. Only its length leaves this file.
//
// A check PAM leaves silent for lock.checkTimeout s is given up, never
// unlocking: PAM's child is a fork of Quickshell, and a log line in it can
// wait forever on a lock the fork took along (pam_unix on a wrong password).
Singleton {
    id: root

    property bool wanted: false
    property bool active: false
    property bool secure: false

    // Cleared on Enter, Escape and when the lock ends
    property string buffer: ""
    readonly property int length: buffer.length
    // "idle", "typing", "verifying" (PAM checks), "wrong", "cleared" (Escape)
    property string state: "idle"
    property bool prompt: false
    // Characters sent to the running check (the dimmed bullets)
    property int checking: 0
    // From the keyboards' Caps Lock LEDs (sysfs); false without one
    property bool capsLock: false
    // PAM's own text (a message or its next prompt)
    property string message: ""
    property bool messageIsError: false

    property string answer: ""
    // respond() leaves responseRequired set, so this marks the prompt answered
    property bool answered: false
    // PAM accepted before the lock was secure: unlocks once it is
    property bool unlockPending: false
    // Losses in a row; a secure lock or unlock() ends the streak
    property int losses: 0
    property bool releaseOnSecure: false
    property var missingPam: ({})
    property bool started: false

    readonly property bool beforeSleep: Settings.values.lock.beforeSleep
    readonly property int checkTimeout: Settings.values.lock.checkTimeout

    function lock(): void {
        acquire();
    }

    // Drops an unlock that waits for the compositor: back to the prompt. Every
    // lock, a lost lock and sleep run it first.
    function cancelUnlock(): void {
        const waiting = unlockPending;
        unlockPending = false;
        if (waiting) {
            resetInput();
            wake();
        }
    }

    function acquire(): void {
        cancelUnlock();
        if (active)
            return;
        resetInput();
        wanted = true;
        if (!active)
            lost("could not take the session lock");
    }

    function lost(why: string): void {
        cancelUnlock();
        // A running check belongs to the lost lock: its success would end the retries
        if (pam.active)
            resetInput();
        wanted = false;
        losses++;
        if (losses === 1) {
            console.warn(`lock: ${why}; trying again in a second`);
        } else if (losses === 2) {
            console.warn(`lock: ${why} again; the session is not locked, trying every ${retry.later / 1000} s until it is`);
            Bus.notify({
                appName: "Lock",
                icon: "system-lock-screen",
                summary: "Couldn't lock the screen",
                body: `The session is not locked. Trying again every ${retry.later / 1000} s.`,
                urgency: NotificationUrgency.Critical
            });
        }
        retry.restart();
    }

    // A hot reload found the session locked by the previous generation
    function adopt(): void {
        wanted = true;
        if (!active)
            lost("the reload did not keep the session lock");
    }

    function report(isActive: bool, isSecure: bool): void {
        active = isActive;
        secure = isActive && isSecure;
    }

    // Only for PAM's success and logind's Unlock, never on a failure. While the
    // lock is lost it unlocks nothing, it only ends the retries.
    function unlock(): void {
        if (!active) {
            retry.stop();
            losses = 0;
            return;
        }
        if (!secure) {
            unlockPending = true;
            return;
        }
        unlockPending = false;
        wanted = false;
    }

    onActiveChanged: {
        if (active) {
            readCapsLock();
            return;
        }
        if (wanted) {
            lost("the session lock ended without an unlock");
            return;
        }
        unlockPending = false;
        releaseOnSecure = false;
        pam.abort();
        resetInput();
        logind.setLockedHint(false);
    }

    onSecureChanged: {
        if (!secure)
            return;
        retry.stop();
        losses = 0;
        logind.setLockedHint(true);
        if (releaseOnSecure) {
            releaseOnSecure = false;
            logind.releaseSleepDelay();
        }
        if (unlockPending)
            unlock();
    }

    // Clears the input and aborts a running check (it could accept later, with
    // nothing on screen)
    function resetInput(): void {
        if (pam.active)
            pam.abort();
        answered = false;
        buffer = "";
        answer = "";
        state = "idle";
        message = "";
        messageIsError = false;
        prompt = false;
        checking = 0;
        stateTimer.stop();
        restTimer.stop();
        checkTimer.stop();
    }

    function wake(): void {
        prompt = true;
        restTimer.restart();
    }

    onPromptChanged: if (prompt)
        readCapsLock()

    function readCapsLock(): void {
        capsRead.run();
    }

    function input(text: string): void {
        if (text === buffer || state === "verifying")
            return;
        // Dead keys and compose arrive as text, without a key event
        if (text !== "")
            wake();
        buffer = text;
        state = text === "" ? "idle" : "typing";
        stateTimer.stop();
    }

    // Escape; while PAM checks it also gives up the check (a hung PAM module
    // would leave no way to try again)
    function clear(): void {
        buffer = "";
        if (state === "verifying") {
            pam.abort();
            checkTimer.stop();
            answer = "";
            answered = false;
            unlockPending = false;
        }
        state = "cleared";
        stateTimer.restart();
    }

    function submit(): void {
        if (!active || buffer === "")
            return;
        if (pam.active) {
            if (!pam.responseRequired || answered)
                return;
            const text = buffer;
            checking = text.length;
            buffer = "";
            answered = true;
            state = "verifying";
            pam.respond(text);
            awaitPam();
            return;
        }
        answer = buffer;
        checking = buffer.length;
        buffer = "";
        message = "";
        messageIsError = false;
        state = "verifying";
        stateTimer.stop();
        if (startPam()) {
            awaitPam();
        } else {
            answer = "";
            showWrong();
        }
    }

    // PAM has checkTimeout seconds for its next word
    function awaitPam(): void {
        if (checkTimeout > 0)
            checkTimer.restart();
        else
            checkTimer.stop();
    }

    function giveUpCheck(): void {
        if (!pam.active)
            return;
        console.warn(`lock: PAM gave no answer within ${checkTimeout} s; the check was given up`);
        pam.abort();
        answer = "";
        answered = false;
        checking = 0;
        message = "Couldn't check the password, try again";
        messageIsError = true;
        state = buffer === "" ? "idle" : "typing";
        stateTimer.stop();
        wake();
    }

    // lock.pam's service, else /etc/pam.d's, else the package's pam/myelin.
    // PamContext checks the file first, so a missing one never falls through to
    // PAM's "other".
    function pamServices(): var {
        const c = Settings.values.lock.pam;
        const list = [];
        if (c.directory !== "")
            list.push([c.directory, c.service]);
        list.push(["/etc/pam.d", c.service]);
        list.push([Quickshell.shellDir + "/pam", "myelin"]);
        return list;
    }

    function startPam(): bool {
        const list = pamServices();
        for (let i = 0; i < list.length; i++) {
            const [dir, service] = list[i];
            if (missingPam[dir + "/" + service] && i + 1 < list.length)
                continue;
            pam.configDirectory = dir;
            pam.config = service;
            if (pam.start())
                return true;
            const path = dir + "/" + service;
            if (!missingPam[path] && i + 1 < list.length) {
                missingPam[path] = true;
                console.warn(`lock: PAM service ${path} is missing; using ${list[i + 1].join("/")}`);
            }
        }
        console.warn("lock: no PAM service could start; the password can't be checked");
        return false;
    }

    function pamAsked(): void {
        answered = false;
        if (pam.responseRequired) {
            if (!pam.responseVisible && answer !== "") {
                const text = answer;
                answer = "";
                answered = true;
                pam.respond(text);
                awaitPam();
                return;
            }
            // A further prompt (a second factor): shown; the next Enter answers it
            checkTimer.stop();
            answer = "";
            message = pam.message;
            messageIsError = false;
            state = buffer === "" ? "idle" : "typing";
            return;
        }
        message = pam.message;
        messageIsError = pam.messageIsError;
        awaitPam();
    }

    function pamDone(result: int): void {
        checkTimer.stop();
        answer = "";
        answered = false;
        if (result === PamResult.Success) {
            unlock();
            return;
        }
        if (result === PamResult.Error)
            console.warn("lock: PAM could not check the password");
        showWrong();
    }

    function showWrong(): void {
        state = "wrong";
        stateTimer.restart();
    }

    // Before sleep: lock, then release the sleep delay once secure (logind waits
    // at most InhibitDelayMaxSec). After the wake-up the delay is taken again.
    function sleeping(start: bool): void {
        if (!beforeSleep)
            return;
        if (!start) {
            releaseOnSecure = false;
            logind.takeSleepDelay();
            return;
        }
        // A waiting unlock or a running check could unlock during the sleep
        cancelUnlock();
        if (pam.active)
            resetInput();
        if (secure) {
            logind.releaseSleepDelay();
            return;
        }
        releaseOnSecure = true;
        lock();
    }

    onBeforeSleepChanged: {
        if (!started)
            return;
        if (beforeSleep)
            logind.takeSleepDelay();
        else
            logind.releaseSleepDelay();
    }

    // Prints "on" when a Caps Lock LED is lit; the sysfs root as $1
    Job {
        id: capsRead

        command: ["sh", "-c", 'for f in "$1"/class/leds/*::capslock/brightness; do [ -r "$f" ] && read -r v < "$f" && [ "$v" != 0 ] && echo on && exit 0; done; true', "sh", Paths.sysfs]
        onFinished: (code, out) => root.capsLock = out.trim() === "on"
    }

    PamContext {
        id: pam

        onPamMessage: root.pamAsked()
        onError: error => console.warn("lock: PAM error:", PamError.toString(error))
        onCompleted: result => root.pamDone(result)
    }

    Logind {
        id: logind

        onLockRequested: root.lock()
        onUnlockRequested: {
            if (Settings.values.lock.logindUnlock)
                root.unlock();
        }
        onPrepareForSleep: start => root.sleeping(start)
        // Locked before this start: the last run crashed or restarted while locked
        onAvailableChanged: {
            if (available && lockedHint && !root.active) {
                console.info("lock: logind says the session is locked; locking again");
                root.lock();
            }
        }
    }

    Timer {
        id: retry

        readonly property int later: 5000

        interval: root.losses > 1 ? later : 1000
        onTriggered: {
            if (!root.active)
                root.acquire();
        }
    }

    // Back to rest after 30 s without a key, unless PAM checks or waits
    Timer {
        id: restTimer

        interval: 30000
        onTriggered: {
            if (root.state === "verifying" || pam.active)
                return;
            root.buffer = "";
            root.prompt = false;
            root.state = "idle";
        }
    }

    Timer {
        id: checkTimer

        interval: root.checkTimeout * 1000
        onTriggered: root.giveUpCheck()
    }

    Timer {
        id: stateTimer

        interval: 1500
        onTriggered: {
            if (root.state === "wrong" || root.state === "cleared")
                root.state = root.buffer === "" ? "idle" : "typing";
        }
    }

    Component.onCompleted: Qt.callLater(() => {
        started = true;
        if (beforeSleep)
            logind.takeSleepDelay();
    })
}

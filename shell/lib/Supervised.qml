pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// A long-running command kept running while `wanted` is true; SIGTERM when it turns false (not a failure).
// A run that ends on its own is a crash: restarted after a `backoff` delay while `retries` allow, else
// gaveUp(). A failed start is retried only with `retryFailedStart`. Each time `wanted` turns true the failure
// count starts afresh. Callers write their own warnings.
Scope {
    id: root

    property list<string> command
    property var environment: ({})
    property bool wanted: false
    // Delay (ms) before the first restart, the second, ...; the last one repeats
    property list<int> backoff: [1000]
    // Restarts after failures in a row; -1: no limit
    property int retries: -1
    // After a run longer than this (ms) the next failure counts as the first again; 0: never
    property int resetAfter: 0
    property bool retryFailedStart: false
    // The current run's last non-empty stderr line
    property string lastError: ""

    signal line(text: string)
    signal errorLine(text: string)
    // A run ended: on its own, on request, or it could not be started
    signal ended
    signal retrying
    // Not on PATH, not executable
    signal failedStart
    // A run ended on its own; `failures` in a row, this one included
    signal crashed(failures: int)
    // No restart left: stopped until `wanted` turns true again or restart()
    signal gaveUp

    // Starts afresh: forgets failures and a pending restart; a running command restarts once it ended.
    // Nothing while not wanted.
    function restart(): void {
        proc.failures = 0;
        retry.stop();
        if (!wanted)
            return;
        if (proc.running)
            halt();
        else
            start();
    }

    // Only while not running: setting `running` on a running Process starts it again once this run ended
    function start(): void {
        lastError = "";
        proc.began = false;
        proc.running = true;
    }

    // Also cancels a start still waiting for Quickshell's reload to finish
    function halt(): void {
        if (proc.running)
            proc.stopping = true;
        proc.running = false;
    }

    // After each signal: a handler that called restart() started a new run, which owns what follows
    function handleEnd(): void {
        const requested = proc.stopping;
        const began = proc.began;
        proc.stopping = false;
        ended();
        if (proc.running)
            return;
        if (requested) {
            // Wanted again while the stop was on its way
            if (wanted)
                start();
            return;
        }
        if (!wanted)
            return;
        if (!began) {
            failedStart();
            if (proc.running || !retryFailedStart)
                return;
        } else if (resetAfter > 0 && runTime.elapsedMs() > resetAfter) {
            proc.failures = 0;
        }
        proc.failures++;
        if (began) {
            crashed(proc.failures);
            if (proc.running)
                return;
        }
        if (retries >= 0 && proc.failures > retries) {
            gaveUp();
            return;
        }
        retry.interval = backoff[Math.min(proc.failures, backoff.length) - 1];
        retry.start();
    }

    // Also at creation when `wanted` starts out true
    onWantedChanged: {
        if (wanted) {
            restart();
        } else {
            retry.stop();
            halt();
        }
    }

    Process {
        id: proc

        // false: the command could not be started
        property bool began: false
        // A stop on request is on its way
        property bool stopping: false
        // Ends on their own in a row (failed starts too with retryFailedStart)
        property int failures: 0

        command: root.command
        environment: root.environment

        onStarted: {
            began = true;
            runTime.restart();
        }
        // Also after a failed start, which sends no exited()
        onRunningChanged: if (!running)
            root.handleEnd()

        // SplitParser can hand an empty line over glued to the next one ("\n..."): split again
        stdout: SplitParser {
            onRead: text => {
                for (const l of text.split("\n"))
                    root.line(l);
            }
        }
        stderr: SplitParser {
            onRead: text => {
                for (const l of text.split("\n")) {
                    if (l !== "")
                        root.lastError = l;
                    root.errorLine(l);
                }
            }
        }
    }

    // Since the current run started
    ElapsedTimer {
        id: runTime
    }

    Timer {
        id: retry

        onTriggered: if (root.wanted && !proc.running) {
            root.retrying();
            root.start();
        }
    }
}

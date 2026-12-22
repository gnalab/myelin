//@ pragma StateDir $BASE/myelin
import QtQuick
import Quickshell
import qs.lib

// The services suite, unit phase: Job and Supervised on their own (fake commands
// `fake <plan>`), all cases at once on one timeline; logs "EV <case> <text>".
ShellRoot {
    id: root

    property real t0: 0
    property int next: 0
    property var steps: []
    property bool handlerRan: false
    property bool createWanted: true

    function ev(text) {
        console.log("EV " + text);
    }

    function q(s) {
        return JSON.stringify(s);
    }

    readonly property var timeline: [
        [100, () => jMissing.run()],
        [100, () => jNormal.run()],
        [200, () => {
                jCoalesce.run();
                jCoalesce.run();
                jCoalesce.run();
            }],
        [300, () => {
                jHandler.run();
                jHandler.run();
            }],
        [100, () => pClip.wanted = true],
        [4000, () => pClip.wanted = false],
        [500, () => pCreate.wanted = false],
        [500, () => root.createWanted = false],
        [200, () => dynamic.active = true],
        [1500, () => dynamic.active = false],
        [100, () => pNoStart.wanted = true],
        [100, () => pNoStartRetry.wanted = true],
        [100, () => pRestart.wanted = true],
        [600, () => pRestart.restart()],
        [1500, () => pRestart.wanted = false],
        [100, () => pGiveUp.wanted = true],
        [1000, () => pGiveUp.wanted = false],
        [1100, () => pGiveUp.wanted = true],
        [100, () => pGlue.wanted = true],
        [100, () => pWait.wanted = true],
        [300, () => pWait.wanted = false],
        [800, () => pWait.wanted = true],
        [1500, () => pWait.wanted = false],
        [100, () => pReEnded.wanted = true],
        [100, () => pReStop.wanted = true],
        [400, () => pReStop.restart()],
        [100, () => pReCrashed.wanted = true],
        [100, () => pReFailed.wanted = true],
        [1500, () => {
                pReEnded.wanted = false;
                pReStop.wanted = false;
                pReCrashed.wanted = false;
                pReFailed.wanted = false;
            }],
        [5000, () => Qt.quit()]
    ]

    Component.onCompleted: {
        t0 = Date.now();
        ev("t0 " + t0);
        steps = timeline.slice().sort((a, b) => a[0] - b[0]);
        tick.running = true;
    }

    Timer {
        id: tick
        interval: 20
        repeat: true
        onTriggered: {
            const now = Date.now() - root.t0;
            while (root.next < root.steps.length && root.steps[root.next][0] <= now)
                root.steps[root.next++][1]();
        }
    }

    // Job: a command that is not there
    Job {
        id: jMissing
        command: ["nonexistent-f6a"]
        onFinished: (code, out, err) => root.ev(`j-missing finished ${code} ${root.q(out)} ${root.q(err)} busy=${busy}`)
    }

    // Job: exit code, stdout and stderr
    Job {
        id: jNormal
        command: ["fake", "jn"]
        onFinished: (code, out, err) => root.ev(`j-normal finished ${code} ${root.q(out)} ${root.q(err)}`)
    }

    // Job: three run()s at once: two runs, busy throughout
    Job {
        id: jCoalesce
        command: ["fake", "jc"]
        onBusyChanged: root.ev(`j-coalesce busy=${busy}`)
        onFinished: code => root.ev(`j-coalesce finished ${code}`)
    }

    // Job: a run() pending and another from the finished() handler: one more run, not two
    Job {
        id: jHandler
        command: ["fake", "jh"]
        onFinished: code => {
            root.ev(`j-handler finished ${code}`);
            if (!root.handlerRan) {
                root.handlerRan = true;
                run();
            }
        }
    }

    // Clipboard-shaped (its delays / 10): backoff doubling to a cap, a good run resets the count,
    // one warning per run of failures
    Supervised {
        id: pClip
        command: ["fake", "pc"]
        backoff: [100, 200, 400, 800, 1600, 3200, 6000]
        resetAfter: 1000
        onCrashed: failures => {
            root.ev(`p-clip crashed ${failures}`);
            if (failures === 1)
                console.warn("probe: pc stopped; restarting");
        }
        onRetrying: root.ev("p-clip retrying")
        onEnded: root.ev("p-clip ended")
        onGaveUp: root.ev("p-clip gaveUp")
    }

    // Wanted at creation: one start
    Supervised {
        id: pCreate
        command: ["fake", "pcr"]
        wanted: true
        onEnded: root.ev("p-create ended")
        onCrashed: root.ev("p-create crashed")
    }

    // Wanted at creation through a binding: one start
    Supervised {
        command: ["fake", "pcb"]
        wanted: root.createWanted
        onEnded: root.ev("p-create-bind ended")
    }

    // Created after Quickshell's reload, wanted at creation (a literal and a binding): one start
    // each, so the restart after the crash waits for the backoff
    LazyLoader {
        id: dynamic

        Scope {
            Supervised {
                command: ["fake", "pdyn"]
                wanted: true
                backoff: [300]
                onCrashed: root.ev("p-dyn crashed")
                onRetrying: root.ev("p-dyn retrying")
            }
            Supervised {
                command: ["fake", "pdynb"]
                wanted: root.createWanted || dynamic.active
                backoff: [300]
                onCrashed: root.ev("p-dyn-bind crashed")
                onRetrying: root.ev("p-dyn-bind retrying")
            }
        }
    }

    // Not on PATH, no retry
    Supervised {
        id: pNoStart
        command: ["nonexistent-f6b"]
        onFailedStart: root.ev("p-nostart failedStart")
        onEnded: root.ev("p-nostart ended")
        onCrashed: root.ev("p-nostart crashed")
        onRetrying: root.ev("p-nostart retrying")
        onGaveUp: root.ev("p-nostart gaveUp")
    }

    // Not on PATH, retried twice
    Supervised {
        id: pNoStartRetry
        command: ["nonexistent-f6c"]
        backoff: [200]
        retries: 2
        retryFailedStart: true
        onFailedStart: root.ev("p-nostart-retry failedStart")
        onCrashed: root.ev("p-nostart-retry crashed")
        onRetrying: root.ev("p-nostart-retry retrying")
        onGaveUp: root.ev("p-nostart-retry gaveUp")
    }

    // restart() while running: stopped and started again, no crash
    Supervised {
        id: pRestart
        command: ["fake", "prs"]
        onEnded: root.ev("p-restart ended")
        onCrashed: root.ev("p-restart crashed")
        onRetrying: root.ev("p-restart retrying")
    }

    // Gives up after one restart; wanted again: the count starts afresh
    Supervised {
        id: pGiveUp
        command: ["fake", "pg"]
        backoff: [100]
        retries: 1
        onCrashed: failures => root.ev(`p-giveup crashed ${failures}`)
        onGaveUp: root.ev("p-giveup gaveUp")
    }

    // Lines split on "\n" again; lastError the last non-empty stderr line, cleared on each start
    Supervised {
        id: pGlue
        command: ["fake", "pgl"]
        backoff: [300]
        retries: 1
        onLine: text => root.ev(`p-glue line ${root.q(text)}`)
        onErrorLine: text => root.ev(`p-glue errorLine ${root.q(text)}`)
        onCrashed: root.ev(`p-glue crashed lastError=${root.q(lastError)}`)
        onGaveUp: root.ev(`p-glue gaveUp lastError=${root.q(lastError)}`)
    }

    // restart() from a handler: the new run owns what follows; the end that called it emits
    // nothing more and starts nothing (else: a spurious failedStart, a second running=true that
    // restarts the next crash at once, a gaveUp while running)
    Supervised {
        id: pReEnded
        property bool done: false
        command: ["fake", "pre"]
        backoff: [300]
        onEnded: if (!done) {
            done = true;
            restart();
        }
        onFailedStart: root.ev("p-re-ended failedStart")
        onCrashed: failures => root.ev(`p-re-ended crashed ${failures}`)
        onRetrying: root.ev("p-re-ended retrying")
    }

    Supervised {
        id: pReStop
        property int ends: 0
        command: ["fake", "prst"]
        backoff: [300]
        onEnded: {
            root.ev("p-re-stop ended");
            if (++ends === 1)
                restart();
        }
        onCrashed: failures => root.ev(`p-re-stop crashed ${failures}`)
        onRetrying: root.ev("p-re-stop retrying")
    }

    Supervised {
        id: pReCrashed
        property bool done: false
        command: ["fake", "prc"]
        backoff: [300]
        retries: 0
        onCrashed: failures => {
            root.ev(`p-re-crashed crashed ${failures}`);
            if (!done) {
                done = true;
                restart();
            }
        }
        onGaveUp: root.ev("p-re-crashed gaveUp")
        onRetrying: root.ev("p-re-crashed retrying")
    }

    Supervised {
        id: pReFailed
        property bool done: false
        command: ["nonexistent-f6d"]
        backoff: [300]
        retries: 1
        retryFailedStart: true
        onFailedStart: {
            root.ev("p-re-failed failedStart");
            if (!done) {
                done = true;
                restart();
            }
        }
        onGaveUp: root.ev("p-re-failed gaveUp")
        onRetrying: root.ev("p-re-failed retrying")
    }

    // Not wanted during the wait for a restart: no restart; wanted again: starts at once
    Supervised {
        id: pWait
        command: ["fake", "pw"]
        backoff: [500]
        onCrashed: root.ev("p-wait crashed")
        onRetrying: root.ev("p-wait retrying")
        onEnded: root.ev("p-wait ended")
    }
}

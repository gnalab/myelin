// The step runner of a test config (shell.sh's testlib copies it to
// <config>/testlib; `import qs.testlib`). `steps` is a list of functions run
// one after another, each in its own turn of the event loop (bindings and
// Qt.callLater merges settle in between). A step may return
//   waitFor(cond, ms, what)  the next step runs once cond() is true; after
//                            ms (default 5000) it fails "timed out waiting for <what>"
//   hold(ms)                 the next step runs ms later (a time window: what
//                            must not happen, or must have stopped)
// or nothing (the next step at once). find/findAll look an item up by its
// objectName or a test, piece/pieces by its shared piece's kind.
// check/ok print one line per assert:
//   PASS <prefix><name>
//   FAIL <prefix><name> :: <detail>
// and after the last step `DONE <passed> <failed>`, then Qt.quit() (the
// runner of the shell stops it on that line too: tests/lib/shell.sh runqml).
// A step that throws is a FAIL of its own; the steps after it still run.
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: runner

    // Put before every assert's name (e.g. a case's "set: ")
    property string prefix: ""
    property var steps: []
    // Starts with the first step on the first tick after the config loaded
    property bool autoStart: true
    property int passed: 0
    property int failed: 0
    property int at: -1
    property bool done: false
    // What the current step waits for: { until, deadline, what } or { deadline }
    property var waiting: null

    function say(line: string): void {
        console.warn(line);
    }

    function ok(name: string, cond: var, detail: var): bool {
        if (cond) {
            passed++;
            say(`PASS ${prefix}${name}`);
        } else {
            failed++;
            say(`FAIL ${prefix}${name} :: ${typeof detail === "string" ? detail : JSON.stringify(detail)}`);
        }
        return !!cond;
    }

    // got and want alike as JSON (key order counts)
    function check(name: string, got: var, want: var): bool {
        const g = JSON.stringify(got), w = JSON.stringify(want);
        return ok(name, g === w, `got ${g} want ${w}`);
    }

    function waitFor(cond: var, ms: var, what: var): var {
        return {
            until: cond,
            ms: ms ?? 5000,
            what: what ?? "a condition"
        };
    }

    function hold(ms: int): var {
        return {
            ms: ms
        };
    }

    // The items under `root` (its children, depth first) for which `match`
    // holds: a function of the item, or a string, the item's objectName
    function findAll(root: var, match: var): var {
        const test = typeof match === "string" ? x => x.objectName === match : match;
        let out = [];
        for (const c of root?.children ?? []) {
            if (test(c))
                out.push(c);
            out = out.concat(findAll(c, test));
        }
        return out;
    }

    function find(root: var, match: var): var {
        return findAll(root, match)[0] ?? null;
    }

    // The items under `root` that are the shared piece `kind` (their `piece`
    // property, the piece's type name), named `name` (objectName) when
    // given; piece(): the first of them, or null
    function pieces(root: var, kind: string, name: var): var {
        return findAll(root, x => x.piece === kind && (name === undefined || x.objectName === name));
    }

    function piece(root: var, kind: string, name: var): var {
        return pieces(root, kind, name)[0] ?? null;
    }

    // Runs `sh -c cmd`; returns { done, code, out, err }, filled in when it
    // exits (wait with waitFor(() => h.done))
    function run(cmd: string): var {
        const h = {
            done: false,
            code: -1,
            out: "",
            err: ""
        };
        const p = proc.createObject(runner, {
            command: ["sh", "-c", cmd]
        });
        // Assigned, not passed to createObject (that would hand over a copy)
        p.handle = h;
        p.running = true;
        return h;
    }

    property Component proc: Component {
        Process {
            id: p

            property var handle
            property bool outDone: false
            property bool errDone: false
            property int code: -1
            property bool exited: false

            function finish(): void {
                if (!exited || !outDone || !errDone)
                    return;
                handle.code = code;
                handle.out = out.text;
                handle.err = err.text;
                handle.done = true;
                Qt.callLater(p.destroy);
            }

            stdout: StdioCollector {
                id: out

                onStreamFinished: {
                    p.outDone = true;
                    p.finish();
                }
            }
            stderr: StdioCollector {
                id: err

                onStreamFinished: {
                    p.errDone = true;
                    p.finish();
                }
            }
            onExited: c => {
                code = c;
                exited = true;
                finish();
            }
        }
    }

    function start(): void {
        at = -1;
        next();
    }

    function next(): void {
        waiting = null;
        at++;
        if (at >= steps.length) {
            if (!done) {
                done = true;
                say(`DONE ${passed} ${failed}`);
                Qt.quit();
            }
            return;
        }
        let r;
        try {
            r = steps[at]();
        } catch (e) {
            ok(`step ${at} threw`, false, `${e}${e?.stack ? " at " + e.stack.split("\n")[0] : ""}`);
        }
        if (r && typeof r === "object" && r.ms !== undefined)
            waiting = {
                until: r.until ?? null,
                deadline: Date.now() + r.ms,
                what: r.what ?? ""
            };
        else
            Qt.callLater(next);
    }

    property Timer tick: Timer {
        interval: 10
        repeat: true
        running: runner.waiting !== null
        onTriggered: {
            const w = runner.waiting;
            if (w === null)
                return;
            let met = false;
            if (w.until) {
                try {
                    met = !!w.until();
                } catch (e) {
                    met = false;
                }
            }
            if (met) {
                runner.next();
            } else if (Date.now() >= w.deadline) {
                if (w.until)
                    runner.ok(`step ${runner.at}: timed out waiting for ${w.what}`, false, "");
                runner.next();
            }
        }
    }

    property Timer starter: Timer {
        interval: 0
        running: runner.autoStart
        onTriggered: runner.start()
    }
}

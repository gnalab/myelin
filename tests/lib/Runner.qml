// A test config's step runner (testlib, `import qs.testlib`). `steps`: functions run one per turn of the
// event loop (bindings and Qt.callLater settle in between). A step may return
//   waitFor(cond, ms, what)  next step once cond() is true; after ms (default 5000) "timed out waiting for <what>"
//   hold(ms)                 next step ms later (a window in which something must not happen)
// or nothing (next step at once). find/findAll by objectName or a test, piece/pieces by QML type.
// Asserts print "PASS <prefix><name>" or "FAIL <prefix><name> :: <detail>"; after the last step
// `DONE <passed> <failed>`, then Qt.quit(). A step that throws is a FAIL; later steps still run.
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: runner

    // Put before every assert's name (e.g. a case's "set: ")
    property string prefix: ""
    property var steps: []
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

    // Items under `root` (depth first) where `match` holds: a function of the item, or an objectName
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

    // Items under `root` of `type` (instanceof: derived types count), named `name` when given;
    // piece(): the first, or null
    function pieces(root: var, type: var, name: var): var {
        return findAll(root, x => x instanceof type && (name === undefined || x.objectName === name));
    }

    function piece(root: var, type: var, name: var): var {
        return pieces(root, type, name)[0] ?? null;
    }

    // Runs `sh -c cmd`; returns { done, code, out, err }, filled in on exit (waitFor(() => h.done))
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

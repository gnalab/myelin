// A held Stepper button speeds up (controls/Stepper.qml; design "General
// rules" F): one step on the press, after Theme.stepRepeatDelay (400 ms)
// one every Theme.stepRepeatInterval (100 ms), and from the Stepper's
// burstAfter (2 s) on ten at a time. The single steps are counted (16
// repeats between 400 ms and 2 s), so a late timer stretches the times but
// never changes the steps; the times are checked as never early. Real
// pointer events (QtTest's TestCase, never run as a test case itself).
pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import Quickshell

import qs.controls
import qs.testlib
import qs.theme

ShellRoot {
    id: root

    // Each step: [value, ms after the press]
    property var moves: []
    property real pressedAt: 0
    property int atRelease: 0
    // A timer may fire this much early (Qt's coarse timers: 5 % of its
    // interval), each of a row of them
    readonly property int early: 25

    function more(): var {
        return t.find(st, x => x.steps !== undefined && x.steps > 0);
    }
    function deltas(): var {
        return moves.map((m, i) => m[0] - (i > 0 ? moves[i - 1][0] : 0));
    }

    FloatingWindow {
        implicitWidth: 400
        implicitHeight: 200
        visible: true
        color: "black"

        Stepper {
            id: st

            x: 40
            y: 20
            min: 0
            max: 10000
            step: 1
            onMoved: v => {
                value = v;
                root.moves = root.moves.concat([[v, Date.now() - root.pressedAt]]);
            }
        }

        TestCase {
            id: tc

            name: "hold"
            when: false
        }
    }

    Runner {
        id: t

        prefix: "hold: "
        steps: [() => t.waitFor(() => root.more()?.width > 0, 5000, "the stepper laid out"), () => {
                t.check("burst after 16 repeats", st.burstRepeats, 16);
                root.pressedAt = Date.now();
                tc.mousePress(root.more(), 5, 5);
                // The press, 16 single repeats, then three bursts
                return t.waitFor(() => root.moves.length >= 20, 10000, "20 steps while held");
            }, () => {
                tc.mouseRelease(root.more(), 5, 5);
                root.atRelease = root.moves.length;
                const d = root.deltas();
                t.check("one step on the press, 16 repeats of one", d.slice(0, 17), Array(17).fill(1));
                t.check("then ten at a time", d.slice(17).every(x => x === 10) ? d.slice(17, 20) : d.slice(17), [10, 10, 10]);
                const at = root.moves.map(m => m[1]);
                t.ok("the press steps at once", at[0] < 300, at[0]);
                t.ok("the first repeat after the delay", at[1] >= Theme.stepRepeatDelay - root.early, at[1]);
                const gaps = at.slice(2).map((x, i) => x - at[i + 1]);
                t.ok("a repeat every interval, never sooner", gaps.every(g => g >= Theme.stepRepeatInterval - root.early), gaps);
                t.ok("the burst after burstAfter", at[17] >= 0.95 * st.burstAfter - root.early, at[17]);
                return t.hold(400);
            }, () => {
                t.check("stops on release", root.moves.length, root.atRelease);
            }]
    }
}

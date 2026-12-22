//@ pragma StateDir $BASE/myelin
// A held Stepper button repeats at Qt's button rate (controls/Stepper.qml,
// autoRepeat, Qt's default timing): nothing on the press, a step after
// 300 ms, one every 100 ms, one more on the release, then none. One step at a time all along (no speed-up).
// The times are checked as never early. A click without a hold steps once.
// Real pointer events (QtTest's TestCase, never run as a test case itself).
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
    // Qt's button repeat: the first after this long, then one every interval
    readonly property int delay: 300
    readonly property int interval: 100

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
                // A click: one step
                tc.mouseClick(root.more(), 5, 5);
                t.check("a click steps once", root.deltas(), [1]);
                root.moves = [];
                st.value = 0;
                root.pressedAt = Date.now();
                tc.mousePress(root.more(), 5, 5);
                t.check("nothing on the press", root.moves.length, 0);
                return t.waitFor(() => root.moves.length >= 12, 10000, "12 steps while held");
            }, () => {
                tc.mouseRelease(root.more(), 5, 5);
                root.atRelease = root.moves.length;
                const d = root.deltas();
                t.check("one step at a time", d.every(x => x === 1), true);
                const at = root.moves.map(m => m[1]);
                t.ok("the first repeat after the delay", at[0] >= root.delay - root.early, at[0]);
                // (the last step is the release's)
                const gaps = at.slice(1).map((x, i) => x - at[i]);
                t.ok("a repeat every interval, never sooner", gaps.slice(0, -1).every(g => g >= root.interval - root.early), gaps);
                return t.hold(400);
            }, () => {
                t.check("stops on release", root.moves.length, root.atRelease);
            }]
    }
}

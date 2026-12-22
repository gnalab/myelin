//@ pragma StateDir $BASE/myelin
// The Stepper control (controls/Stepper.qml, the settings page's number
// control) in a copy of the installed shell: steps without drift, the ends,
// press and hold, keys and the focus ring. Real pointer and key events
// (QtTest's TestCase, never run as a test case itself).
import QtQuick
import QtTest
import Quickshell

import qs.controls
import qs.testlib

ShellRoot {
    id: root

    property var moves: []
    property real held: 0

    function eq(name: string, got: var, want: var): bool {
        return t.check(name, got, want);
    }
    function setup(value: real, min: real, max: real, step: real): void {
        st.value = value;
        st.min = min;
        st.max = max;
        st.step = step;
        moves = [];
    }
    // The − and + buttons (the items with `steps`)
    function buttons(): var {
        const b = t.findAll(st, x => x.steps !== undefined);
        return {
            less: b.find(x => x.steps < 0),
            more: b.find(x => x.steps > 0)
        };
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
            unit: "%"
            onMoved: v => {
                value = v;
                root.moves = root.moves.concat([v]);
            }
        }

        TestCase {
            id: tc

            name: "stepper"
            when: false
        }
    }

    Runner {
        id: t

        prefix: "stepper: "
        steps: [() => t.waitFor(() => root.buttons().more?.width > 0, 5000, "the stepper laid out"), () => {
                // 0.1 steps without drift, stopping at max
                setup(0.8, 0.5, 1.5, 0.1);
                for (let i = 0; i < 7; i++)
                    st.stepBy(1);
                eq("0.1 steps", moves, [0.9, 1, 1.1, 1.2, 1.3, 1.4, 1.5]);
                eq("past max refused", st.stepBy(1), false);
                eq("no move past max", moves.length, 7);
                eq("down from max", (st.stepBy(-1), st.value), 1.4);
                // island.scale's 0.05
                setup(0.8, 0.5, 1.5, 0.05);
                for (let i = 0; i < 7; i++)
                    st.stepBy(1);
                eq("0.05 steps to 1.15", st.value, 1.15);
                eq("shown", t.find(st, x => x instanceof TextInput)?.text, "1.15");
                // Whole numbers clamp at the ends
                setup(48, 0, 50, 5);
                st.stepBy(1);
                eq("clamped at max", st.value, 50);
                eq("atMax", st.atMax, true);
                setup(2, 0, 50, 5);
                st.stepBy(-1);
                eq("clamped at min", st.value, 0);
                const b = buttons();
                eq("less off at min", b.less.enabled, false);
                eq("more on", b.more.enabled, true);
                setup(50, 0, 50, 5);
                eq("more off at max", buttons().more.enabled, false);
                eq("less on", buttons().less.enabled, true);
                // Held: repeats, stops at max
                setup(1, 0, 5, 1);
                tc.mousePress(buttons().more, 5, 5);
                return t.waitFor(() => st.value === 5, 5000, "the held button to reach max");
            }, () => {
                eq("held to max", st.value, 5);
                eq("one move per step", moves, [2, 3, 4, 5]);
                return t.hold(400);
            }, () => {
                eq("held at max: no more moves", moves, [2, 3, 4, 5]);
                tc.mouseRelease(buttons().more, 5, 5);
                setup(0, 0, 100, 1);
                tc.mousePress(buttons().more, 5, 5);
                return t.waitFor(() => st.value >= 3, 5000, "the held button to repeat");
            }, () => {
                tc.mouseRelease(buttons().more, 5, 5);
                root.held = st.value;
                t.ok("repeated while held", st.value >= 3, st.value);
                return t.hold(400);
            }, () => {
                eq("stops on release", st.value, root.held);
                // Keys with the focus ring
                setup(5, 0, 10, 1);
                st.forceActiveFocus(Qt.TabFocusReason);
                tc.keyClick(Qt.Key_Right);
                eq("Right steps", st.value, 6);
                tc.keyClick(Qt.Key_Left);
                tc.keyClick(Qt.Key_Left);
                eq("Left steps", st.value, 4);
                const ring = t.find(st, x => x instanceof FocusRing);
                eq("ring shown", ring?.shown, true);
                tc.mousePress(buttons().less, 5, 5);
                tc.mouseRelease(buttons().less, 5, 5);
                eq("ring hidden by the pointer", ring?.shown, false);
                eq("pointer stepped", st.value, 3);
            }]
    }
}

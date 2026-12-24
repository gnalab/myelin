//@ pragma StateDir $BASE/myelin
pragma ComponentBehavior: Bound

// A NumberField typing in a LevelRow: a press outside the field ends the typing (a slider drag, a button,
// an empty spot), the press still reaches the control under it. Pointer events through QtTest's TestCase.

import QtQuick
import QtQuick.Templates as T
import QtTest
import Quickshell

import qs.ui.controls
import qs.ui.patterns
import qs.testlib

ShellRoot {
    id: root

    property int presses: 0

    FloatingWindow {
        id: win

        implicitWidth: 640
        implicitHeight: 480
        visible: true
        color: "black"

        T.Control {
            id: holder

            focus: true
            width: 10
            height: 10
        }

        LevelRow {
            id: lr

            x: 20
            y: 40
            width: 400
            typing: true
            value: 0.5
            onMoved: v => value = v
            onTyped: v => value = v
        }

        Button {
            id: btn

            x: 20
            y: 200
            text: "Other"
            onClicked: root.presses++
        }

        TestCase {
            id: tc

            name: "press-out"
            when: false
        }
    }

    Runner {
        id: t

        prefix: "pressout: "

        function shown(): string {
            return t.find(lr.field, x => x instanceof TextInput)?.text ?? "?";
        }
        function slider(): var {
            return t.find(lr, x => x instanceof Slider);
        }

        steps: [() => t.waitFor(() => lr.width > 0 && slider() !== null && slider().width > 0, 5000, "laid out"), () => {
                holder.forceActiveFocus();
                lr.edit();
                t.check("typing at first", lr.field.editing, true);
                const s = slider();
                tc.mousePress(s, s.width * 0.2, s.height / 2);
                tc.mouseMove(s, s.width * 0.8, s.height / 2);
                tc.mouseRelease(s, s.width * 0.8, s.height / 2);
                t.check("a slider drag ends typing", lr.field.editing, false);
                t.ok("the slider still moved", lr.value > 0.7, lr.value);
                t.check("the field shows the dragged level", shown(), String(Math.round(lr.value * 100)));
                t.check("the focus back where it was", holder.activeFocus, true);
            }, () => {
                lr.edit();
                tc.mouseClick(btn, btn.width / 2, btn.height / 2);
                t.check("a button click ends typing", lr.field.editing, false);
                t.check("the button still clicked", root.presses, 1);
            }, () => {
                lr.edit();
                tc.mouseClick(win.contentItem, 600, 450);
                t.check("an empty click ends typing", lr.field.editing, false);
            }, () => {
                lr.edit();
                const f = lr.field;
                tc.mouseClick(f, f.width / 2, f.height / 2);
                t.check("a click in the field keeps typing", lr.field.editing, true);
                lr.field.cancel();
            }]
    }
}

pragma ComponentBehavior: Bound

import QtQuick

import qs.lib
import qs.theme

// A number between two quiet IconButtons, − and +: `value` (a NumberField:
// its `unit` after it, a click or Enter types it) from `min` to `max`, by
// `step`. A press on − or + steps once; held, it repeats after
// Theme.stepRepeatDelay, every Theme.stepRepeatInterval, and from
// `burstAfter` on (from the press) ten steps at a time, until released or
// the end is reached (design "General rules" F). Each step emits
// `moved(value)`: the value plus or minus `step` (or ten), rounded to the
// step's decimals (0.1 steps never drift to 0.30000000000000004) and kept
// within min..max; a typed number emits it too, rounded to a multiple of
// `step`. − is disabled at `min`, + at `max`. Left and Right step while it
// has the keyboard focus (a view gives it), Enter types; the focus ring
// shows then, and hides again once the pointer steps it. While the number is
// typed nothing steps. The buttons grab their press, so a row under the
// stepper doesn't see it.
Item {
    id: root

    readonly property string piece: "Stepper"

    property real value: 0
    property real min: -Infinity
    property real max: Infinity
    property real step: 1
    property string unit: ""

    readonly property bool atMin: value <= min
    readonly property bool atMax: value >= max
    readonly property bool editing: valueField.editing
    // A held button steps ten at a time this long after its press (design
    // "General rules" F; no Theme token: Theme.qml has the delay and the
    // interval only)
    readonly property int burstAfter: 2000
    readonly property int burstSteps: 10
    // The repeats before the burst: at a steady rate, the repeat that falls
    // at burstAfter is the first of ten steps. Counted, not timed, so a late
    // timer (a loaded machine) never skips the single steps
    readonly property int burstRepeats: Math.ceil((burstAfter - Theme.stepRepeatDelay) / Theme.stepRepeatInterval)

    signal moved(value: real)

    // `value` moved by `steps` steps, rounded and kept within min..max
    function stepped(steps: int): real {
        return Steps.stepped(value, steps, step, min, max);
    }

    // Steps `steps` times (one direction); false when already at that end
    // or while the number is typed
    function stepBy(steps: int): bool {
        if (steps < 0 && atMin || steps > 0 && atMax || editing)
            return false;
        moved(stepped(steps));
        return true;
    }

    implicitWidth: line.implicitWidth
    implicitHeight: line.implicitHeight

    Accessible.role: Accessible.SpinBox
    Accessible.name: valueField.Accessible.name

    Keys.onLeftPressed: {
        ring.keyUsed();
        stepBy(-1);
    }
    Keys.onRightPressed: {
        ring.keyUsed();
        stepBy(1);
    }
    Keys.onReturnPressed: valueField.edit()
    Keys.onEnterPressed: valueField.edit()

    FocusRing {
        id: ring

        control: root
        cornerRadius: Theme.controlRadius
    }

    // − or +: steps by `steps` on a press, again while held
    component StepButton: IconButton {
        id: button

        required property int steps
        // Held down and still able to step: at its end the button turns
        // disabled, which stops the repeat
        readonly property bool held: pressed && enabled
        // Repeats since the press
        property int repeats: 0

        icon: steps < 0 ? Icons.minus : Icons.plus
        name: steps < 0 ? "Less" : "More"
        enabled: steps < 0 ? !root.atMin : !root.atMax

        onHeldChanged: {
            if (!held) {
                repeat.stop();
                return;
            }
            ring.pointerUsed();
            root.stepBy(steps);
            repeats = 0;
            repeat.interval = Theme.stepRepeatDelay;
            repeat.start();
        }

        Timer {
            id: repeat

            repeat: true
            onTriggered: {
                interval = Theme.stepRepeatInterval;
                root.stepBy(button.repeats >= root.burstRepeats ? root.burstSteps * button.steps : button.steps);
                button.repeats++;
            }
        }
    }

    Row {
        id: line

        spacing: Theme.gap

        StepButton {
            id: less

            steps: -1
        }

        // The value and its unit, centred in Theme.stepperValueWidth at least
        NumberField {
            id: valueField

            width: Math.max(Theme.stepperValueWidth, implicitWidth)
            value: root.value
            min: root.min
            max: root.max
            step: root.step
            unit: root.unit
            onTyped: v => root.moved(v)
        }

        StepButton {
            id: more

            steps: 1
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.lib
import qs.theme

// A number between two quiet IconButtons, − and +: `value` (a NumberField:
// its `unit` after it, a click or Enter types it) from `min` to `max`, by
// `step`. A click on − or + steps once; held, it repeats at Qt's button
// rate (autoRepeat: after 300 ms, every 100 ms) until released or the end is
// reached. Each step emits `moved(value)`: the value plus or minus `step`,
// rounded to the step's decimals (0.1 steps never drift to
// 0.30000000000000004) and kept within min..max; a typed number emits it
// too, rounded to a multiple of `step`. − is disabled at `min`, + at `max`.
// Left and Right step while it has the keyboard focus (a view gives it),
// Enter types; the focus ring shows then, and hides again once the pointer
// steps it. While the number is typed nothing steps. The buttons take their
// press, so a row under the stepper doesn't see it.
T.Control {
    id: root

    property real value: 0
    property real min: -Infinity
    property real max: Infinity
    property real step: 1
    property string unit: ""

    readonly property bool atMin: value <= min
    readonly property bool atMax: value >= max
    readonly property bool editing: valueField.editing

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

    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    padding: 0
    implicitWidth: line.implicitWidth
    implicitHeight: line.implicitHeight

    Accessible.role: Accessible.SpinBox
    Accessible.name: valueField.Accessible.name

    Keys.onLeftPressed: root.stepBy(-1)
    Keys.onRightPressed: root.stepBy(1)
    Keys.onReturnPressed: valueField.edit()
    Keys.onEnterPressed: valueField.edit()

    background: Item {
        FocusRing {
            id: ring

            control: root
            cornerRadius: Theme.controlRadius
        }
    }

    // − or +: steps by `steps` on a click, again while held
    component StepButton: IconButton {
        required property int steps

        icon.name: steps < 0 ? "minus" : "plus"
        name: steps < 0 ? "Less" : "More"
        enabled: steps < 0 ? !root.atMin : !root.atMax
        autoRepeat: true

        onPressed: ring.pointerUsed()
        onClicked: root.stepBy(steps)
    }

    contentItem: Row {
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

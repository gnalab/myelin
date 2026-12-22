pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.lib
import qs.theme

// A number (a NumberField: click or Enter types it) between quiet − and + buttons, from `min` to `max`
// by `step`. A click steps once; held, it repeats at Qt's autoRepeat rate until released or at the end.
// Each step or typed number emits `moved(value)`, rounded (Steps.stepped) and clamped. − is disabled at
// `min`, + at `max`. Left and Right step with the keyboard focus; nothing steps while typing. The buttons
// take their press, so a row under the stepper doesn't see it.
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

    // Steps `steps` times in one direction; false at that end or while typing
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

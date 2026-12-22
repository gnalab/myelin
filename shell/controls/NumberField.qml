pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.lib
import qs.theme
import qs.widgets

// A number that takes typing (design "General rules" F): Qt's text field
// holding `value`, its `unit` after it, dimmer ("%" glued, any other after a
// space, as Format.unitText writes it), from `min` to `max`, rounded to
// `step`. With `typing`, a click on it, or Enter while it has the keyboard
// focus (a view gives it, or its control calls edit()), selects the number
// for typing in a box; `editing` is true then, and the control it sits in
// leaves its own keys and wheel alone. Enter takes the number, and so does
// the focus going elsewhere: kept within min..max (a number out of range
// shows its limit, never an error) and rounded to a multiple of `step`, then
// `typed(v)` (the view sets `value`). Esc leaves the value as it was, and so
// does a text that is no number ("", "-"). After Enter or Esc the focus goes
// back where it was before the typing. type(text): the typing done at once
// (tests); accept() and cancel() are Enter and Esc.
Item {
    id: root

    property real value: 0
    property real min: -Infinity
    property real max: Infinity
    property real step: 1
    property string unit: ""
    property bool typing: true
    readonly property bool editing: editState.on
    // The value as shown: no float noise (0.30000000000000004)
    readonly property string valueText: String(Number(value.toFixed(6)))

    signal typed(value: real)

    // `v` within min..max and on a multiple of `step`, rounded to the step's
    // decimals
    function snapped(v: real): real {
        if (!(step > 0))
            return Math.max(min, Math.min(max, v));
        return Steps.stepped(Math.round(v / step) * step, 0, step, min, max);
    }

    // The number selected for typing (no-op without `typing`)
    function edit(): void {
        if (!typing || editState.on)
            return;
        editState.back = Window.activeFocusItem;
        editState.backReason = (editState.back as T.Control)?.focusReason ?? Qt.OtherFocusReason;
        // (set, not bound: a value that changes now leaves the typing alone)
        input.text = valueText;
        editState.on = true;
        input.forceActiveFocus();
        input.selectAll();
    }

    function type(text: string): void {
        edit();
        if (editState.on)
            input.text = text;
    }

    function accept(): void {
        if (!editState.on)
            return;
        const v = Number(input.text.trim().replace(",", "."));
        const number = input.text.trim() !== "" && isFinite(v);
        finish();
        if (number)
            typed(snapped(v));
    }

    function cancel(): void {
        if (editState.on)
            finish();
    }

    // Typing ends: the text back to the value, the focus back where it was
    function finish(): void {
        editState.on = false;
        input.text = Qt.binding(() => root.valueText);
        const back = editState.back;
        editState.back = null;
        // (with the reason it had: a focus ring shown before shows again)
        if (input.activeFocus && back)
            back.forceActiveFocus(editState.backReason);
    }

    implicitWidth: typingRow.implicitWidth + 2 * Theme.gapSmall
    implicitHeight: Theme.controlHeight

    Accessible.role: Accessible.EditableText
    Accessible.name: valueText + Format.unitText(unit)

    // Enter types; Left and Right while typing stay in the text (at its ends
    // too: the control around doesn't step then)
    Keys.onPressed: event => {
        if (root.editing && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
            event.accepted = true;
            return;
        }
        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter || !root.typing)
            return;
        event.accepted = true;
        root.edit();
    }

    QtObject {
        id: editState

        property bool on: false
        // What had the focus before the typing, and why it had it
        property Item back: null
        property int backReason: Qt.OtherFocusReason
    }

    // The box while typing: the number selected, the unit beside it
    Rectangle {
        anchors.fill: parent
        visible: root.editing
        radius: Theme.controlRadius
        color: Theme.fillSubtle
        border.width: 1
        border.color: Theme.accent
    }

    Row {
        id: typingRow

        anchors.centerIn: parent

        T.TextField {
            id: input

            padding: 0
            // Qt's text field takes no size from its text (its implicit resize
            // is off): without these it is 0 tall and draws nothing
            implicitWidth: contentWidth + leftPadding + rightPadding
            implicitHeight: contentHeight + topPadding + bottomPadding
            readOnly: !root.editing
            activeFocusOnPress: false
            // Shown while not typing too: Tab passes it by
            activeFocusOnTab: false
            text: root.valueText
            // Digits, one sign, one decimal point (or comma)
            validator: RegularExpressionValidator {
                regularExpression: /-?[0-9]*[.,]?[0-9]*/
            }
            color: Theme.ink
            selectionColor: Theme.selection
            selectedTextColor: Theme.ink
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            font.features: Theme.tabularDigits

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                    root.accept();
                else if (event.key === Qt.Key_Escape)
                    root.cancel();
                else
                    return;
                event.accepted = true;
            }
            // Left elsewhere (a click, another control): the typed number
            // taken, as Enter does, the focus left where it went
            onActiveFocusChanged: if (!activeFocus && root.editing)
                root.accept()
        }

        Label {
            anchors.verticalCenter: input.verticalCenter
            visible: root.unit !== ""
            text: Format.unitText(root.unit)
            color: Theme.inkMuted
        }
    }

    // A click types (over the field, which takes no focus from a press
    // itself: the focus before the typing is kept to go back to); while
    // typing, presses go to the field
    Item {
        anchors.fill: parent

        TapHandler {
            enabled: root.typing && !root.editing
            gesturePolicy: TapHandler.WithinBounds
            onTapped: root.edit()
        }
    }
}

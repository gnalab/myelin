pragma ComponentBehavior: Bound

import QtQuick

import qs.lib
import qs.theme
import qs.widgets

// A number that takes typing (design "General rules" F): `value` (its `unit`
// after it, dimmer: "%" glued, any other after a space, as Format.unitText
// writes it) from `min` to `max`, rounded to `step`. With `typing`, a click
// on it, or Enter while it has the keyboard focus (a view gives it, or its
// control calls edit()), selects the number for typing in a box, the unit
// beside it; `editing` is true then, and the control it sits in leaves its
// own keys and wheel alone. Enter takes the number: kept within min..max
// (a number out of range shows its limit, never an error) and rounded to a
// multiple of `step`, then `typed(v)` (the view sets `value`). Esc, or the
// focus going elsewhere, leaves the value as it was. A text that is no
// number is left like Esc. Focus goes back where it was before the typing.
// type(text): the typing done at once (tests); accept() and cancel() are
// Enter and Esc.
Item {
    id: root

    readonly property string piece: "NumberField"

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
        finish();
        if (input.text.trim() !== "" && isFinite(v))
            typed(snapped(v));
    }

    function cancel(): void {
        if (editState.on)
            finish();
    }

    // Typing ends: the focus back where it was
    function finish(): void {
        editState.on = false;
        const back = editState.back;
        editState.back = null;
        if (input.activeFocus && back)
            back.forceActiveFocus();
    }

    implicitWidth: Math.max(shown.implicitWidth, typingRow.implicitWidth) + 2 * Theme.gapSmall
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
        // What had the focus before the typing
        property Item back: null
    }

    // The value, centred; a click types it
    Row {
        id: shown

        anchors.centerIn: parent
        visible: !root.editing

        Label {
            text: root.valueText
            tabular: true
        }

        Label {
            visible: root.unit !== ""
            text: Format.unitText(root.unit)
            color: Theme.inkMuted
        }
    }

    TapHandler {
        enabled: root.typing && !root.editing
        gesturePolicy: TapHandler.WithinBounds
        onTapped: root.edit()
    }

    // The box while typing: the number selected, the unit beside it
    Rectangle {
        anchors.fill: parent
        visible: root.editing
        radius: Theme.controlRadius
        color: Theme.fillSubtle
        border.width: 1
        border.color: Theme.accent

        Row {
            id: typingRow

            anchors.centerIn: parent

            TextInput {
                id: input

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
                // Left elsewhere (a click, another control): as it was
                onActiveFocusChanged: if (!activeFocus && root.editing)
                    root.cancel()
            }

            Label {
                anchors.verticalCenter: input.verticalCenter
                visible: root.unit !== ""
                text: Format.unitText(root.unit)
                color: Theme.inkMuted
            }
        }
    }
}

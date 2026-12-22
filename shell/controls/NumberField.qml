pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.lib
import qs.theme
import qs.widgets

// A number that takes typing: `value` with its dimmer `unit` (Format.unitText), from `min` to `max`, by
// `step`. With `typing`, a click or Enter with the keyboard focus (or edit()) selects the number in a box;
// `editing` is true then, and the control around it leaves its keys and wheel alone. Enter or the focus
// leaving takes the number, clamped (out of range shows the limit, never an error) and rounded to a
// multiple of `step`, as `typed(v)`; the view sets `value`. Esc, or a text that is no number ("", "-"),
// keeps the value. Afterwards the focus goes back where it was. type(text) types at once (tests);
// accept() and cancel() are Enter and Esc.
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

    // `v` within min..max, on a multiple of `step`, rounded to the step's decimals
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
        // Set, not bound: a value changing meanwhile leaves the typing alone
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
        // With its old reason, so a focus ring shown before shows again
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
            // T.TextField takes no size from its text: without these it is 0 tall and draws nothing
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
            // Focus leaving takes the typed number, as Enter does, and leaves the focus where it went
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

    // While typing, a press anywhere outside the field ends the typing as Enter does; the press still
    // reaches what is under it (a slider drag then shows in the number)
    Item {
        parent: root.Window.contentItem
        anchors.fill: parent
        z: 1000000
        visible: root.editing

        PointHandler {
            onActiveChanged: if (active && !root.contains(root.mapFromItem(null, point.scenePosition)))
                root.accept()
        }
    }

    // A click starts typing (the field itself takes no focus from a press, so the focus before typing is
    // kept to go back to); while typing, presses go to the field
    Item {
        anchors.fill: parent

        TapHandler {
            enabled: root.typing && !root.editing
            gesturePolicy: TapHandler.WithinBounds
            onTapped: root.edit()
        }
    }
}

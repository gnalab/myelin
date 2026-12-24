pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.lib
import qs.theme
import qs.ui.widgets

import "../../lib/Place.js" as Place

// A number that takes typing: `value` with its `unit`, from `min` to `max` by `step`, read as a row's end value
// (secondary, tabular digits, dim), as high as a control at its `place` (Place.js), the digits' ink centred in
// it and the unit on their baseline; as wide as its text, which sits on its right edge (`horizontalAlignment`
// Qt.AlignHCenter: in the middle). With `typing`, a click or Enter (or edit()) selects the number in a box drawn
// Theme.typingInset past the text at the sides, the text staying where it is; `editing` is true then, and the
// control around it leaves its keys and wheel alone. Enter or the focus leaving takes the number, clamped (out of
// range shows the limit, never an error) and rounded to `step`, as `typed(v)`; the view sets `value`. Esc, or a
// text that is no number, keeps the value. Afterwards the focus goes back where it was. type(text): tests.
Item {
    id: root

    property real value: 0
    property real min: -Infinity
    property real max: Infinity
    property real step: 1
    property string unit: ""
    property bool typing: true
    property int horizontalAlignment: Qt.AlignRight
    readonly property bool editing: editState.on
    readonly property string place: Place.of(root)
    // The value as shown: no float noise (0.30000000000000004)
    readonly property string valueText: String(Number(value.toFixed(6)))

    signal typed(value: real)

    function snapped(v: real): real {
        if (!(step > 0))
            return Math.max(min, Math.min(max, v));
        return Steps.stepped(Math.round(v / step) * step, 0, step, min, max);
    }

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

    function finish(): void {
        editState.on = false;
        input.text = Qt.binding(() => root.valueText);
        const back = editState.back;
        editState.back = null;
        // With its old reason, so a focus ring shown before shows again
        if (input.activeFocus && back)
            back.forceActiveFocus(editState.backReason);
    }

    implicitWidth: typingRow.implicitWidth
    implicitHeight: place === "row" ? Theme.controlHeight : Theme.formHeight

    Accessible.role: Accessible.EditableText
    Accessible.name: valueText + Format.unitText(unit)

    // Enter types; Left and Right while typing stay in the text (at its ends too)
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
        property Item back: null
        property int backReason: Qt.OtherFocusReason
    }

    // The typing box, and where a click starts typing
    Item {
        id: box

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: typingRow.left
        anchors.right: typingRow.right
        anchors.leftMargin: -Theme.typingInset
        anchors.rightMargin: -Theme.typingInset
    }

    Rectangle {
        anchors.fill: box
        visible: root.editing
        radius: Theme.controlRadius
        color: Theme.fillSubtle
        border.width: 1
        border.color: Theme.accent
    }

    Row {
        id: typingRow

        x: root.horizontalAlignment === Qt.AlignHCenter ? Math.round((root.width - width) / 2) : root.width - width
        height: parent.height

        // A digit's ink from the baseline: 1, flat at both ends (0 overshoots them)
        TextMetrics {
            id: digitInk

            font: input.font
            text: "1"
        }

        // The digits' ink centred in the control, to the device pixel; the unit on their baseline
        T.TextField {
            id: input

            readonly property real dpr: Window.window?.devicePixelRatio ?? 1

            y: Math.round((typingRow.height / 2 - digitInk.tightBoundingRect.y - digitInk.tightBoundingRect.height / 2 - baselineOffset) * dpr) / dpr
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
            color: root.editing ? Theme.ink : Theme.textRoles.secondary.ink
            selectionColor: Theme.selection
            selectedTextColor: Theme.ink
            font: Theme.roleFont("secondary", true)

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
            anchors.baseline: input.baseline
            visible: root.unit !== ""
            text: Format.unitText(root.unit)
            role: "secondary"
            tabular: true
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
            onActiveChanged: if (active && !box.contains(box.mapFromItem(null, point.scenePosition)))
                root.accept()
        }
    }

    // A click starts typing (the field takes no focus from a press, so the focus before is kept to go back
    // to); while typing, presses go to the field
    Item {
        anchors.fill: box

        TapHandler {
            enabled: root.typing && !root.editing
            gesturePolicy: TapHandler.WithinBounds
            onTapped: root.edit()
        }
    }
}

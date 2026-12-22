pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.theme

// A control's keyboard focus: an accent ring Theme.focusRingGap off its
// parent's edge. Only for focus from the keyboard: on a Qt control while it
// has visualFocus (the focus came by a key: Qt.TabFocusReason, which our key
// moves pass), until the control reports a pointer use (pointerUsed(): a
// click, a drag, the wheel; its focusReason becomes Qt.MouseFocusReason);
// on our own items while `control` has the active focus, hidden by a pointer
// use too and shown again on its next key (keyUsed()). `cornerRadius`: the
// parent's radius; the ring's corners follow it around the gap.
Rectangle {
    id: root

    property Item control: parent
    property real cornerRadius: 0
    property bool byPointer: false
    readonly property T.Control qtControl: control as T.Control
    readonly property bool shown: qtControl !== null ? qtControl.visualFocus : control !== null && control.activeFocus && !byPointer

    function pointerUsed(): void {
        if (qtControl !== null)
            qtControl.focusReason = Qt.MouseFocusReason;
        else
            byPointer = true;
    }
    function keyUsed(): void {
        byPointer = false;
    }

    anchors.fill: parent
    anchors.margins: -(Theme.focusRingGap + Theme.focusRingWidth)
    visible: shown
    radius: cornerRadius > 0 ? cornerRadius + Theme.focusRingGap + Theme.focusRingWidth : 0
    color: "transparent"
    border.width: Theme.focusRingWidth
    border.color: Theme.accentInk

    // New focus starts from the keyboard's side (a press doesn't take it)
    Connections {
        target: root.control

        function onActiveFocusChanged(): void {
            root.byPointer = false;
        }
    }
}

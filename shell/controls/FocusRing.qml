pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.theme

// A control's keyboard focus: an accent ring Theme.focusRingGap off its
// parent's edge, while `control` (a Qt control) has visualFocus: the focus
// came by a key (Qt.TabFocusReason, which our key moves pass), and no
// pointer use since (pointerUsed(): a click, a drag, the wheel; the
// control's focusReason becomes Qt.MouseFocusReason). `cornerRadius`: the
// parent's radius; the ring's corners follow it around the gap.
Rectangle {
    id: root

    property T.Control control: null
    property real cornerRadius: 0
    readonly property bool shown: control?.visualFocus ?? false

    function pointerUsed(): void {
        if (control !== null)
            control.focusReason = Qt.MouseFocusReason;
    }

    anchors.fill: parent
    anchors.margins: -(Theme.focusRingGap + Theme.focusRingWidth)
    visible: shown
    radius: cornerRadius > 0 ? cornerRadius + Theme.focusRingGap + Theme.focusRingWidth : 0
    color: "transparent"
    border.width: Theme.focusRingWidth
    border.color: Theme.accentInk
}

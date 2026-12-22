pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.theme

// An accent ring Theme.focusRingGap outside its parent while `control` has visualFocus: focus came by a
// key (our key moves pass Qt.TabFocusReason) and the pointer hasn't been used since (pointerUsed() sets
// Qt.MouseFocusReason). `cornerRadius`: the parent's; the ring's corners follow it around the gap.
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

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.theme

// The scroll bar of `flick`, outside the view's clip (so not attached): a thin track and thumb, shown while
// the content is taller than the view, centred in the `lane` px right of `edge` (inside `edge` with no lane).
T.ScrollBar {
    id: root

    required property Flickable flick
    property real edge: 0
    property real lane: 0
    readonly property bool scrolls: flick.contentHeight > flick.height + 0.5
    readonly property real span: Math.max(1, flick.contentHeight - flick.height)

    orientation: Qt.Vertical
    policy: T.ScrollBar.AsNeeded
    active: flick.moving || pressed || hovered
    size: flick.contentHeight > 0 ? Math.min(1, flick.height / flick.contentHeight) : 1
    position: Math.max(0, Math.min(1, (flick.contentY - flick.originY) / span)) * (1 - size)
    minimumSize: height > 0 ? width / height : 0
    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    padding: 0
    x: lane > 0 ? edge + Math.round((lane - width) / 2) : edge - width
    width: Theme.scrollBarWidth
    visible: scrolls

    onPositionChanged: if (pressed)
        flick.contentY = flick.originY + span * Math.max(0, Math.min(1, position / Math.max(0.0001, 1 - size)))

    background: Rectangle {
        radius: width / 2
        color: Theme.track
    }

    contentItem: Rectangle {
        radius: width / 2
        color: root.pressed || hover.hovered ? Theme.scrollThumbHover : Theme.scrollThumb

        HoverHandler {
            id: hover
        }
    }
}

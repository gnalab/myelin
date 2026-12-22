pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.theme

// The scroll bar of a scrolling list or box (`flick`): Qt's scroll bar (not
// attached: it stands outside the view's clip) as a track
// Theme.scrollBarWidth wide, the thumb over it as long as the view's share of
// the content (never shorter than it is wide), where the view is: the ink at
// Theme.scrollThumb, under the pointer or while dragged
// Theme.scrollThumbHover (design "General rules" A). It shows while the
// content is taller than the view (`scrolls`); a drag of the thumb scrolls
// the view, a press on the track moves the thumb there (Qt's). It stands in
// its lane, the `lane` px from `edge` (the view's right edge in its parent,
// outside the view's clip), centred in it; with no lane (0) just inside
// `edge`. Its host (ScrollBox, ListBox) gives it the edge, the lane and the
// view's height.
T.ScrollBar {
    id: root

    required property Flickable flick
    property real edge: 0
    property real lane: 0
    // The content is taller than the view
    readonly property bool scrolls: flick.contentHeight > flick.height + 0.5
    // The content's room to scroll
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

    // A drag or a press moves the view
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

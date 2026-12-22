pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// Playback position, 0..1. A click jumps; a drag shows where it lands and seeks once on release, so the
// player gets one request. While hovered or dragged, `pointerValue` is the value there and a line marks it.
Item {
    id: root

    required property real value
    property bool seekable: false
    // 0..1 under the pointer while it holds the bar
    property real dragValue: 0
    readonly property bool dragging: area.pressed
    readonly property real shown: dragging ? dragValue : value
    // 0..1 under the pointer while it is on the bar or drags; -1 else
    readonly property real pointerValue: dragging ? dragValue : hover.hovered ? at(hover.point.position.x) : -1

    signal seeked(value: real)

    implicitHeight: Theme.seekHeight

    function at(x: real): real {
        return Math.max(0, Math.min(1, x / width));
    }

    Track {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.seekable ? Theme.trackHeight : Theme.trackHeightThin
        value: root.shown
    }

    HoverHandler {
        id: hover

        enabled: root.seekable
    }

    MouseArea {
        id: area

        anchors.fill: parent
        enabled: root.seekable
        onPressed: mouse => root.dragValue = root.at(mouse.x)
        onPositionChanged: mouse => root.dragValue = root.at(mouse.x)
        onReleased: root.seeked(root.dragValue)
    }

    Rectangle {
        visible: root.pointerValue >= 0
        x: Math.round(root.pointerValue * root.width) - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.seekCursorWidth
        height: parent.height
        radius: width / 2
        color: Theme.ink
    }
}

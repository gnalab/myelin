pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// Where playback is in a track, 0..1. Seekable: a click jumps there; a drag
// shows where it will land and jumps once on release, so the player gets one
// request, not one per pixel moved. While the pointer is on it (or drags),
// `pointerValue` is the value under it and a line across the track marks
// the spot; nothing floats over it: the view shows the time there in the
// elapsed time's place (design "Listen" E).
Item {
    id: root

    readonly property string piece: "SeekBar"

    required property real value
    property bool seekable: false
    // 0..1 under the pointer while it holds the bar
    property real dragValue: 0
    readonly property bool dragging: area.pressed
    // What the bar shows: the drag target while dragging, else the position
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

    // The pointer's place: a line across the track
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

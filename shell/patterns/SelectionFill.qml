pragma ComponentBehavior: Bound

import QtQuick

import qs.controls
import qs.theme

// A row's ground: the selection fill while `selected`, else the hover fill while `hovered`. Declare it
// before the row's content.
Item {
    id: root

    property bool selected: false
    property bool hovered: false
    property real radius: 0

    anchors.fill: parent

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.selected ? Theme.selection : "transparent"

        Behavior on color {
            ColorAnimation {
                duration: Theme.quickDuration
            }
        }
    }

    HoverFill {
        radius: root.radius
        color: Theme.hover
        shown: root.hovered && !root.selected
    }
}

pragma ComponentBehavior: Bound

import QtQuick

import qs.ui.controls
import qs.theme

import "../../lib/Ancestor.js" as Ancestor

// A row's ground: the selection fill while `selected`, else the hover fill while `hovered`. Declare it before
// the row's content. Inside an opened Box its corners are the box's (rows span the box: no gap between them, so
// the corners are concentric), else Theme.rowRadius (a closed Box's head is a plain row).
Item {
    id: root

    property bool selected: false
    property bool hovered: false
    readonly property real radius: {
        const box = Ancestor.nearest(root, p => (p as Box) !== null) as Box;
        return box !== null && box.opened ? box.radius : Theme.rowRadius;
    }

    anchors.fill: parent

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        // No fade: a moving selection never leaves a second row lit
        color: root.selected ? Theme.selection : "transparent"
    }

    HoverFill {
        radius: root.radius
        color: Theme.hover
        shown: root.hovered && !root.selected
    }
}

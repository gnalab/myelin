pragma ComponentBehavior: Bound

import QtQuick

// Selects a list's row under the pointer only once the pointer moves: a list
// that re-sorts or scrolls under a still pointer keeps the keyboard's choice
// (the row that slid under the pointer is hovered, not selected). Declare it
// inside the ListView and pass that as `listView`, like ScrollFade; `picked`
// gives the index of the row the pointer moved onto. The first position
// after the pointer came in (or the list appeared under it) only counts as
// the start: Qt also reports hover when the scene changes under a still
// pointer, and that never selects. Takes no clicks and leaves the rows their
// hover (a resting pointer still lights its row): its HoverHandler is the
// ListView's own, on an ancestor of the rows, not an item laid over them
// (an item over the rows takes their hover).
Item {
    id: root

    readonly property string piece: "HoverSelect"

    required property ListView listView

    // Where the pointer was last seen over the list (scene px); none while
    // it is away
    property point last
    property bool seen: false

    signal picked(int index)

    HoverHandler {
        id: hover

        parent: root.listView
        onHoveredChanged: if (!hovered)
            root.seen = false
        onPointChanged: {
            if (!hovered)
                return;
            const at = point.scenePosition;
            if (root.seen && at.x === root.last.x && at.y === root.last.y)
                return;
            const moved = root.seen;
            root.last = at;
            root.seen = true;
            if (!moved)
                return;
            const index = root.listView.indexAt(point.position.x + root.listView.contentX, point.position.y + root.listView.contentY);
            if (index >= 0)
                root.picked(index);
        }
    }
}

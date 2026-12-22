pragma ComponentBehavior: Bound

import QtQuick

// Selects the row under the pointer once the pointer moves, or while the user scrolls the list (wheel,
// drag, flick) under it; a list that re-sorts or scrolls by key under a still pointer keeps the
// keyboard's choice. `picked` gives the index. The first position after
// the pointer came in only starts: Qt also reports hover when the scene changes. Declare it inside the
// ListView (`listView`): an item laid over the rows would take their hover.
Item {
    id: root

    required property ListView listView

    // Last pointer position over the list (scene px)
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

    Connections {
        target: root.listView

        function onContentYChanged(): void {
            if (!hover.hovered || !root.seen || !root.listView.moving)
                return;
            const p = root.listView.mapFromItem(null, root.last.x, root.last.y);
            const index = root.listView.indexAt(p.x + root.listView.contentX, p.y + root.listView.contentY);
            if (index >= 0)
                root.picked(index);
        }
    }
}

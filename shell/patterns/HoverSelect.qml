pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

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

    // The row under scene point `at`, from the view's own frame plus its scroll
    function pickAt(at: point): void {
        const p = listView.mapFromItem(null, at.x, at.y);
        const index = listView.indexAt(p.x + listView.contentX, p.y + listView.contentY);
        if (index >= 0)
            picked(index);
    }

    // TEMPORARY: hover tracing for a hardware bug, on with MYELIN_DEBUG_HOVER=1
    readonly property bool trace: Quickshell.env("MYELIN_DEBUG_HOVER") === "1"

    function say(what: string): void {
        if (trace)
            console.info("hover-debug:", what, "hovered=" + hover.hovered, "seen=" + seen, "moving=" + listView.moving, "flicking=" + listView.flicking, "contentY=" + Math.round(listView.contentY), "last=" + Math.round(last.x) + "," + Math.round(last.y));
    }

    HoverHandler {
        id: hover

        parent: root.listView
        onHoveredChanged: {
            root.say("hoveredChanged");
            if (!hovered)
                root.seen = false;
        }
        onPointChanged: {
            if (!hovered)
                return;
            const at = point.scenePosition;
            root.say("point at=" + at.x.toFixed(2) + "," + at.y.toFixed(2) + " pos=" + point.position.x.toFixed(1) + "," + point.position.y.toFixed(1));
            if (root.seen && at.x === root.last.x && at.y === root.last.y)
                return;
            const moved = root.seen;
            root.last = at;
            root.seen = true;
            if (!moved)
                return;
            root.pickAt(at);
        }
    }

    Connections {
        target: root.listView

        function onContentYChanged(): void {
            root.say("contentY");
            if (!hover.hovered || !root.seen || !root.listView.moving)
                return;
            root.say("pick-on-scroll");
            root.pickAt(root.last);
        }
    }
}

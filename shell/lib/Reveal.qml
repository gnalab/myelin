pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

// Scrolls a list so its selected row shows with room past it (Theme.scrollAhead rows, in px from the
// caller), above and below, so the next rows show before the selection reaches the edge. A list too short
// for the room gets less, never so little that the row is cut.
// Imports only QtQuick, QtQml and Quickshell: every layer may use it.
Singleton {
    // The contentY nearest `contentY` that shows `top` to `bottom` with `ahead` px more on each side where
    // the list has them; the top first where the span doesn't fit. The other arguments are the list's.
    function span(contentY: real, height: real, contentHeight: real, originY: real, top: real, bottom: real, ahead: real): real {
        const margin = Math.max(0, Math.min(ahead, (height - (bottom - top)) / 2));
        let y = contentY;
        if (bottom + margin > y + height)
            y = bottom + margin - height;
        if (top - margin < y)
            y = top - margin;
        return Math.max(originY, Math.min(y, originY + contentHeight - height));
    }

    // Row `i` of `list` in view with `ahead` px past it; positioning first makes the row exist
    function index(list: ListView, i: int, ahead: real): void {
        list.positionViewAtIndex(i, ListView.Contain);
        const row = list.itemAtIndex(i);
        if (row !== null)
            list.contentY = span(list.contentY, list.height, list.contentHeight, list.originY, row.y, row.y + row.height, ahead);
    }
}

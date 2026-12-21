import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.lib
import qs.theme

// A panel's list of rows in a ColumnLayout. `values` are the rows; they are
// compared by identity, so a row that stays the same object keeps its
// delegate while the list changes and only moves. The view sets `delegate`
// and `visible`, and may declare more children (HoverSelect). reveal()
// brings a row into view, again once it has grown.
//
// Folded (`foldedHeight`) it is as tall as its rows, never past its room
// (the least of `room` and `panelRoom`, the share its PanelView gives it) nor
// `maxRows` rows of `rowHeight` and a half (0: no such cap), and never under
// `minRows` rows while it has them; held by either it snaps to a half row,
// its last row cut through the middle so it never looks like it ends there
// (design "General rules" A), and scrolls under a ScrollFade, with a scroll bar
// (ScrollLane) in the lane right of it, the panel's padding (`lane`), outside
// its clip. `unfolded` (set by its PanelView when the panel's folded body
// doesn't fit its maximum): as tall as all its rows, no scroll of its own:
// the panel's body is the one scroll, and reveal() scrolls that one
// (`scroller`). It never has a current item: the view shows the selection
// on its rows (a ListView's current item outlived its row once: a query that
// replaced the selected row's object left the old delegate drawn over the
// new one).
ListView {
    id: root

    readonly property string piece: "ListBox"

    property var values: []
    property real room: Infinity
    property int maxRows: 0
    property int minRows: 0
    // A row's height for the caps above (one line; a view of taller rows
    // sets its own)
    property real rowHeight: Theme.rowHeight
    property real lane: Theme.panelPadding
    // Set by its PanelView: its share of the panel's body, whether it
    // unfolds into the body, the body's ScrollBox and the item the scroll
    // bar is drawn in (the panel itself)
    property real panelRoom: Infinity
    property bool unfolded: false
    property ScrollBox scroller: null
    property Item laneHost: null

    // Its height folded, from its rows and its room (folded(): any room)
    readonly property real foldedHeight: folded(Math.min(room, panelRoom))
    // Folded and held by its room: its rows scroll
    readonly property bool scrolls: !unfolded && contentHeight > height + 0.5

    // The height for `space`: its rows while they fit the space and
    // maxRows rows and a half; else as many whole rows as fit and half of the
    // next (maxRows rows and a half at most); never under minRows rows
    // (while it has them)
    function folded(space: real): real {
        const step = rowHeight + spacing;
        const cap = maxRows > 0 ? Math.min(space, maxRows * step + rowHeight / 2) : space;
        const h = contentHeight <= cap + 0.5 ? contentHeight : Math.max(0, Math.floor((cap - rowHeight / 2) / step)) * step + rowHeight / 2;
        const least = minRows > 0 ? Math.min(contentHeight, minRows * step - spacing) : 0;
        return Math.max(least, h);
    }

    Layout.fillWidth: true
    Layout.preferredHeight: unfolded ? contentHeight : foldedHeight
    clip: true
    interactive: !unfolded
    spacing: Theme.rowGap
    boundsBehavior: Flickable.StopAtBounds
    currentIndex: -1
    keyNavigationEnabled: false

    model: ScriptModel {
        values: root.values
        comparisonMode: ObjectComparison.Identity
    }

    // The row reveal() brought into view, its index and the room past it:
    // shown again when the row grows (a row that opens when selected has
    // its height only once the layout ran). The user scrolling or a new
    // list drops it.
    property Item revealedRow: null
    property int revealedIndex: -1
    property real revealedAhead: 0

    // Row `index` in view; `ahead` (a move key): Theme.scrollAhead
    // one-line rows past it too
    function reveal(index: int, ahead: bool): void {
        revealedAhead = ahead ? Theme.scrollAheadOneLine : 0;
        revealedIndex = index;
        showRevealed();
        revealedRow = itemAtIndex(index);
    }

    // The revealed row in view: in the list's own scroll, or unfolded in the
    // body's (every row is made then)
    function showRevealed(): void {
        const row = itemAtIndex(revealedIndex);
        if (unfolded && scroller && row)
            scroller.reveal(row, revealedAhead > 0);
        else if (!unfolded)
            Reveal.index(root, revealedIndex, revealedAhead);
    }

    onMovementStarted: revealedRow = null
    onValuesChanged: revealedRow = null

    Connections {
        target: root.revealedRow

        function onHeightChanged(): void {
            root.showRevealed();
        }
    }

    ScrollFade {
        flick: root
    }

    // The scroll bar in the lane right of the list, drawn in the panel (the
    // list clips what is in it), where the list is in it: the list's and its
    // ancestors' places summed up to the panel (each a dependency, so it
    // follows them)
    ScrollLane {
        readonly property point at: {
            let x = 0, y = 0;
            for (let p = root; p !== null && p !== root.laneHost; p = p.parent) {
                x += p.x;
                y += p.y;
            }
            return Qt.point(x, y);
        }

        parent: root.laneHost ?? root
        flick: root
        x: root.laneHost ? at.x + root.width + Math.round((root.lane - width) / 2) : root.width - width
        y: root.laneHost ? at.y : 0
        height: root.height
        visible: scrolls && !root.unfolded && root.visible
    }
}

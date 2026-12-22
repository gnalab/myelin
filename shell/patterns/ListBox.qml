pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.lib
import qs.theme

// A panel's list of rows, compared by identity (a row that stays the same object keeps its delegate).
// Folded it is as tall as its rows within `panelRoom`, `maxRows` and `minRows`; held, it cuts its last row
// through the middle so it never looks like it ends, and scrolls with a fade and a ScrollLane in the
// `lane`. `unfolded`: as tall as all rows, the panel body's ScrollBox (`scroller`) is the one scroll.
// It never has a current item: a ListView's current item could outlive its row and stay drawn.
ListView {
    id: root

    property var values: []
    property int maxRows: 0
    property int minRows: 0
    // One row's height for the caps; a view of taller rows sets its own
    property real rowHeight: Theme.rowHeight
    property real lane: Theme.panelPadding
    // Set by its PanelView
    property real panelRoom: Infinity
    property bool unfolded: false
    property ScrollBox scroller: null
    property Item laneHost: null

    readonly property real foldedHeight: folded(panelRoom)
    readonly property bool scrolls: !unfolded && contentHeight > height + 0.5

    // The height in `space`: all rows while they fit, else whole rows and half of the next; never under
    // minRows rows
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

    // The row reveal() showed, shown again when it grows (a row that opens on select has its height only
    // after layout); the user scrolling or a new list drops it
    property Item revealedRow: null
    property int revealedIndex: -1
    property real revealedAhead: 0

    // Row `index` in view; `ahead` (a move key): Theme.scrollAhead rows past it too
    function reveal(index: int, ahead: bool): void {
        revealedAhead = ahead ? Theme.scrollAheadOneLine : 0;
        revealedIndex = index;
        showRevealed();
        revealedRow = itemAtIndex(index);
    }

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

    // Drawn in the panel, since the list clips its children; its place is summed up the ancestors so
    // each is a dependency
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
        edge: root.laneHost ? at.x + root.width : root.width
        lane: root.laneHost ? root.lane : 0
        y: root.laneHost ? at.y : 0
        height: root.height
        visible: scrolls && !root.unfolded && root.visible
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.lib
import qs.theme

import "ListHeight.js" as ListHeight

// A panel's list of rows, compared by identity (a row that stays the same object keeps its delegate).
// As tall as its rows within the `room` its PanelView gives it (ListHeight.of: past it the last row is cut
// through the middle so it never looks like it ends); then it scrolls with a fade and a ScrollLane in the
// `lane`, or inside its right edge while the panel's body (`scroller`) scrolls too.
// It never has a current item: a ListView's current item could outlive its row and stay drawn.
ListView {
    id: root

    property var values: []
    // One row's height, the step of the cut; a view of taller rows sets its own
    property real rowHeight: Theme.rowHeight
    property real lane: Theme.panelPadding
    // Set by its PanelView
    property real room: Infinity
    property ScrollBox scroller: null
    property Item laneHost: null

    readonly property real taken: heightIn(room)
    readonly property bool scrolls: contentHeight > height + 0.5
    // The body scrolls too: the lane goes inside the list's right edge
    readonly property bool nested: scroller !== null && scroller.scrolls

    // The height in `space`
    function heightIn(space: real): real {
        return ListHeight.of(contentHeight, space, rowHeight, spacing, Theme.rowHeightTall);
    }

    Layout.fillWidth: true
    Layout.preferredHeight: taken
    clip: true
    // A short list leaves the wheel to the body
    interactive: scrolls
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

    // In the list's own view, then in the body's while that scrolls too
    function showRevealed(): void {
        Reveal.index(root, revealedIndex, revealedAhead);
        const row = itemAtIndex(revealedIndex);
        if (nested && row)
            scroller.reveal(row, revealedAhead > 0);
    }

    // `item`, a part of a row (a form's line), in view: in the list's own view, then in the body's while
    // that scrolls too
    function revealItem(item: Item): void {
        const top = item.mapToItem(contentItem, 0, 0).y;
        contentY = Reveal.span(contentY, height, contentHeight, originY, top, top + item.height, 0);
        if (nested)
            scroller.reveal(item, false);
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

    // Drawn in the panel's lane, since the list clips its children; its place is summed up the ancestors
    // so each is a dependency. Inside the list's right edge (the list's own child, clipped with it) while
    // the body scrolls, so the two bars never meet.
    ScrollLane {
        readonly property bool inLane: root.laneHost !== null && !root.nested
        readonly property point at: {
            let x = 0, y = 0;
            for (let p = root; p !== null && p !== root.laneHost; p = p.parent) {
                x += p.x;
                y += p.y;
            }
            return Qt.point(x, y);
        }

        parent: inLane ? root.laneHost : root
        flick: root
        edge: inLane ? at.x + root.width : root.width
        lane: inLane ? root.lane : 0
        y: inLane ? at.y : 0
        height: root.height
        visible: scrolls && root.visible
    }
}

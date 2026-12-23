pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.lib
import qs.theme

import "ListHeight.js" as ListHeight

// A panel's list of rows, compared by identity (a row that stays the same object keeps its delegate). As tall
// as its rows within its PanelView's `room` (ListHeight.of: the cut runs through a row's middle), then it
// scrolls with a fade and a ScrollLane in the `lane`, or inside its right edge while the body scrolls too.
// It never has a current item: a ListView's current item could outlive its row and stay drawn.
ListView {
    id: root

    property var values: []
    // Its rows' kind: 1 one-line rows, 2 two-line rows (an ItemRow in it is two lines high even with one)
    property int lines: 1
    // One row's height: the step of the cut and of the room a move key keeps past the selection
    readonly property real rowHeight: lines > 1 ? Theme.rowHeightTall : Theme.rowHeight
    readonly property real ahead: Theme.scrollAhead * (rowHeight + Theme.rowGap)
    // Rows fade in and out and slide to their places, a row fading out still counted in the height. Off by
    // default: a list whose values change on every keystroke rebuilds at once.
    property bool animated: false
    readonly property real rowsHeight: animated ? Math.max(contentHeight, contentItem.childrenRect.height) : contentHeight
    property real lane: Theme.panelPadding
    property real room: Infinity
    property ScrollBox scroller: null
    property Item laneHost: null

    readonly property real taken: heightIn(room)
    readonly property bool scrolls: rowsHeight > height + 0.5
    // The body scrolls too: the lane goes inside the list's right edge
    readonly property bool nested: scroller !== null && scroller.scrolls

    function heightIn(space: real): real {
        return ListHeight.of(rowsHeight, space, rowHeight, spacing);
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

    add: Transition {
        enabled: root.animated

        NumberAnimation {
            property: "opacity"
            from: 0
            to: 1
            duration: Theme.quickDuration
        }
    }
    remove: Transition {
        enabled: root.animated

        NumberAnimation {
            property: "opacity"
            to: 0
            duration: Theme.quickDuration
        }
    }
    displaced: Transition {
        enabled: root.animated

        NumberAnimation {
            property: "y"
            duration: Theme.rowMove
            easing.type: Theme.morphEasing
        }
    }

    // The row reveal() showed, shown again when it grows (a row that opens on select has its height only
    // after layout); scrolling or a new list drops it
    property Item revealedRow: null
    property int revealedIndex: -1
    property real revealedAhead: 0

    // Row `index` in view; `ahead` (a move key): Theme.scrollAhead rows past it too
    function reveal(index: int, ahead: bool): void {
        revealedAhead = ahead ? root.ahead : 0;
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

    // `item`, a part of a row (a form's line), in view: the list's own view, then the body's while it scrolls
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

    // Drawn in the panel's lane, since the list clips its children; its place is summed up the ancestors so
    // each is a dependency. Inside the list's right edge while the body scrolls, so the two bars never meet.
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

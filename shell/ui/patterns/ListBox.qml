pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.lib
import qs.theme

import "ListHeight.js" as ListHeight

// A panel's list of rows, or of Boxes (`kind` "boxes": groupGap apart), compared by identity (a row that stays
// the same object keeps its delegate). As tall as its items within its PanelView's `room`, past it all of the
// room (ListHeight), never under two and a half items; then it scrolls with a fade and a ScrollLane in the
// `lane`, or inside its right edge while the body scrolls too. It never has a current item: a ListView's
// current item could outlive its row and stay drawn.
ListView {
    id: root

    property var values: []
    // "rows", or "boxes": its items are Boxes, groupGap apart, its floor their first two and half the third
    property string kind: "rows"
    // Its rows' kind: 1 one-line rows, 2 two-line rows (an ItemRow in it is two lines high even with one)
    property int lines: 1
    // One row's height: the step of the floor and of the room a move key keeps past the selection
    readonly property real rowHeight: lines > 1 ? Theme.rowHeightTall : Theme.rowHeight
    // A list of Boxes: its first three items' heights, kept while they are out of view (the floor)
    property var firstHeights: []
    readonly property real ahead: Theme.scrollAhead * (rowHeight + Theme.rowGap)
    // Rows fade in and out and slide to their places, a row fading out still counted in the height. Off by
    // default: a list whose values change on every keystroke rebuilds at once.
    property bool animated: false
    // Every item made, not only those in and near the view: contentHeight is then exact with items of
    // different heights (a row with a Box in its place); for lists short enough to make whole
    property bool allMade: false
    readonly property real rowsHeight: animated ? Math.max(contentHeight, contentItem.childrenRect.height) : contentHeight
    property real lane: Theme.panelPadding
    // What its fade fades into (a list in an open Box: the box's fill)
    property color ground: Theme.sunken
    property real room: Infinity
    property ScrollBox scroller: null
    property Item laneHost: null
    // Rows in sections: a function of a row's index giving its section's title ("" for none). A SectionRow
    // delegate titles the first row of a section and puts a Divider above every section but the first.
    property var sectionOf: null

    readonly property real taken: heightIn(room)
    readonly property bool scrolls: rowsHeight > height + 0.5
    // The body scrolls too: the lane goes inside the list's right edge
    readonly property bool nested: scroller !== null && scroller.scrolls

    function heightIn(space: real): real {
        return kind === "boxes" ? ListHeight.ofItems(rowsHeight, space, firstHeights, spacing) : ListHeight.of(rowsHeight, space, rowHeight, spacing);
    }

    // firstHeights again from the first items that have delegates; fewer than before (scrolled out of view):
    // the ones before stay
    function keepFirstHeights(): void {
        const h = [];
        for (let i = 0; i < Math.min(3, count); i++) {
            const item = itemAtIndex(i);
            if (item === null)
                break;
            h.push(item.height);
        }
        if (h.length < Math.min(3, count) && h.length < firstHeights.length)
            return;
        if (h.join() !== firstHeights.join())
            firstHeights = h;
    }

    function sectionAt(index: int): string {
        return sectionOf !== null ? sectionOf(index) : "";
    }

    // The first row, and a row whose section differs from the one above
    function startsSection(index: int): bool {
        return sectionOf !== null && (index === 0 || sectionOf(index) !== sectionOf(index - 1));
    }

    Layout.fillWidth: true
    Layout.preferredHeight: taken
    clip: true
    // A short list leaves the wheel to the body
    interactive: scrolls
    spacing: kind === "boxes" ? Theme.groupGap : Theme.rowGap
    boundsBehavior: Flickable.StopAtBounds
    currentIndex: -1
    keyNavigationEnabled: false

    // A cache buffer as long as its content; set after the layout, since contentHeight follows the items
    // the buffer makes
    Binding on cacheBuffer {
        when: root.allMade
        value: Math.max(0, Math.ceil(root.contentHeight))
        delayed: true
    }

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

    // `item`, a part of an item (a form's line, a Box's row), in view with `ahead` px past it on each side and
    // `below` px more under it (a box's inset): the list's own view, then the body's while it scrolls
    function revealItem(item: Item, ahead = 0, below = 0): void {
        if (allMade) {
            revealedItem = item;
            revealedItemAhead = ahead;
            revealedItemBelow = below;
        }
        const top = item.mapToItem(contentItem, 0, 0).y;
        contentY = Reveal.span(contentY, height, contentHeight, originY, top, top + item.height + below, ahead);
        if (nested)
            scroller.revealBy(item, ahead, below);
    }

    // With every item made: the item revealItem() showed, shown again when the list's height changes (it gets
    // its room after the reveal); scrolling or a new list drops it
    property Item revealedItem: null
    property real revealedItemAhead: 0
    property real revealedItemBelow: 0

    function showRevealedItem(): void {
        // Only while it is in one of the list's items (a Box out of every delegate has no place)
        for (let p = revealedItem; p !== null; p = p.parent) {
            if (p === contentItem) {
                revealItem(revealedItem, revealedItemAhead, revealedItemBelow);
                return;
            }
        }
    }

    onMovementStarted: {
        revealedRow = null;
        revealedItem = null;
    }
    onValuesChanged: {
        revealedRow = null;
        revealedItem = null;
    }
    onContentHeightChanged: {
        if (kind === "boxes")
            keepFirstHeights();
    }
    onHeightChanged: {
        if (revealedItem !== null)
            Qt.callLater(showRevealedItem);
    }
    onCountChanged: {
        if (kind === "boxes")
            keepFirstHeights();
    }

    Connections {
        target: root.revealedRow

        function onHeightChanged(): void {
            root.showRevealed();
        }
    }

    ScrollFade {
        flick: root
        ground: root.ground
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

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.lib
import qs.theme

import "ListHeight.js" as ListHeight

// A panel body that isn't a list of rows (a form, cards, a menu's rows): as tall as its content up to `room`,
// then it scrolls with faded edges and a ScrollLane in the `lane`. Only while it scrolls does it clip and
// take drags and wheel, so otherwise they reach what is under it and a focus ring past its edge shows whole.
// `grows`: a list in a panel's body, sized like a ListBox (rows rowGap apart), its lane inside its right edge
// while the body scrolls too.
Item {
    id: root

    default property alias content: column.data
    property alias spacing: column.spacing
    property real room: Infinity
    property real lane: Theme.panelPadding
    property color ground: Theme.sunken
    property bool grows: false
    // Its rows' kind: 1 one-line rows, 2 two-line rows (in a growable one an ItemRow is two lines high even
    // with one)
    property int lines: 1
    // One row's height: the step of a growable's cut and of the room a move key keeps past the target
    readonly property real rowHeight: lines > 1 ? Theme.rowHeightTall : Theme.rowHeight
    readonly property real ahead: Theme.scrollAhead * (rowHeight + Theme.rowGap)
    property ScrollBox scroller: null
    readonly property alias flick: view
    property alias contentY: view.contentY
    readonly property alias contentHeight: view.contentHeight
    readonly property bool scrolls: bar.scrolls
    readonly property real taken: heightIn(room)
    readonly property bool nested: scroller !== null && scroller.scrolls

    function heightIn(space: real): real {
        return grows ? ListHeight.of(column.implicitHeight, space, rowHeight, spacing) : Math.min(column.implicitHeight, space);
    }

    // `target`: a content item or a y; `ahead` (a move key): Theme.scrollAhead rows past it. An item: then in
    // the body's view while that scrolls too
    function reveal(target: var, ahead: bool): void {
        revealBy(target, ahead ? root.ahead : 0, 0);
    }

    // reveal() with `ahead` px past the target on each side and `below` px more under it (a box's padding)
    function revealBy(target: var, ahead: real, below: real): void {
        let top = target, bottom = target;
        if (typeof target !== "number") {
            top = target.mapToItem(view.contentItem, 0, 0).y;
            bottom = top + target.height;
        }
        view.contentY = Reveal.span(view.contentY, view.height, view.contentHeight, view.originY, top, bottom + below, ahead);
        if (nested && typeof target !== "number")
            scroller.revealBy(target, ahead, below);
    }

    // Lays the content out now: a layout's sizes are only current after its polish. A Layout drops a hidden
    // child's room only when that child's effective visibility changes, so one hidden while its panel was
    // hidden keeps its room: uniformCellSizes there and back invalidates the column first (Layouts have no
    // invalidate() for QML).
    function settle(): void {
        column.uniformCellSizes = !column.uniformCellSizes;
        column.uniformCellSizes = !column.uniformCellSizes;
        column.ensurePolished();
    }

    Layout.fillWidth: true
    Layout.preferredHeight: implicitHeight
    implicitWidth: column.implicitWidth
    implicitHeight: taken

    Flickable {
        id: view

        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: root.scrolls
        interactive: root.scrolls
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: column

            width: view.width
            spacing: root.grows ? Theme.rowGap : 0
        }

        ScrollFade {
            flick: view
            ground: root.ground
        }
    }

    ScrollLane {
        id: bar

        flick: view
        edge: root.width
        lane: root.nested ? 0 : root.lane
        height: root.height
    }
}

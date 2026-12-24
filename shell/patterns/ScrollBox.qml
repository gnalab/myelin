pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.lib
import qs.theme

// A panel body that isn't a list of rows (a form, cards, a menu's rows): as tall as its content up to `room`,
// then it scrolls with faded edges and a ScrollLane in the `lane`. Only while it scrolls does it clip and
// take drags and wheel, so otherwise they reach what is under it and a focus ring past its edge shows whole.
// `kind` "body": a panel's body, each visible child a group, a Divider between two.
Item {
    id: root

    default property alias content: column.data
    property alias spacing: column.spacing
    property real room: Infinity
    property real lane: Theme.panelPadding
    property color ground: Theme.sunken
    // "body": a Divider between two visible children (never above the first); "": no gap between them
    property string kind: ""
    // The children a Divider parts, top down (a Repeater is no child of the column's layout)
    readonly property var groups: kind === "body" ? Array.from(column.children).filter(c => c.visible && (c as Repeater) === null) : []
    // The room a move key keeps past the target: Theme.scrollAhead one-line rows
    readonly property real ahead: Theme.scrollAhead * (Theme.rowHeight + Theme.rowGap)
    readonly property alias flick: view
    // The column the content goes in (for an item moved in later)
    readonly property Item contentColumn: column
    property alias contentY: view.contentY
    readonly property alias contentHeight: view.contentHeight
    readonly property bool scrolls: bar.scrolls
    readonly property real taken: heightIn(room)

    function heightIn(space: real): real {
        return Math.min(column.implicitHeight, space);
    }

    // `target`: a content item or a y; `ahead` (a move key): Theme.scrollAhead rows past it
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
            spacing: root.kind === "body" ? rule.implicitHeight : 0
        }

        // A Divider's height, for the spacing: in no layout, never shown
        Divider {
            id: rule

            visible: false
        }

        Repeater {
            model: root.groups.slice(1)

            Divider {
                required property Item modelData

                y: modelData.y - height
                width: column.width
            }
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
        lane: root.lane
        height: root.height
    }
}

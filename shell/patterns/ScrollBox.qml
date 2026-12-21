pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.lib
import qs.theme

// A panel's body that isn't a list of rows (a form open inside a list,
// notification cards; a menu's rows): its content in a column, as tall as
// the content up to `room`, then it scrolls. Scrolling shows itself: the
// cut edges fade into `ground` (ScrollFade), and while the content is taller
// than the box a scroll bar (ScrollLane) stands in its lane, the `lane` px
// right of the box (the padding of what holds it: Theme.panelPadding in a
// panel, Theme.menuPadding in a menu), centred in it; the box itself doesn't
// clip it. Only while it scrolls does it clip its content and take the
// pointer's drags and wheel (else they reach what is under it, and a focus
// ring past its edge shows whole). reveal() brings an item of the content
// (or a y in it) into view, with Theme.scrollAhead rows past it for a move
// key. `spacing`: between the content's items.
Item {
    id: root

    readonly property string piece: "ScrollBox"

    default property alias content: column.data
    property alias spacing: column.spacing
    property real room: Infinity
    property real lane: Theme.panelPadding
    property color ground: Theme.sunken
    readonly property alias flick: view
    property alias contentY: view.contentY
    readonly property alias contentHeight: view.contentHeight
    // The content is taller than the box: the scroll bar shows
    readonly property bool scrolls: bar.scrolls

    // `target` an item of the content, or a y in it; `ahead` (a move key):
    // Theme.scrollAhead one-line rows past it too, where the content has
    // them
    function reveal(target: var, ahead: bool): void {
        let top = target, bottom = target;
        if (typeof target !== "number") {
            top = target.mapToItem(view.contentItem, 0, 0).y;
            bottom = top + target.height;
        }
        view.contentY = Reveal.span(view.contentY, view.height, view.contentHeight, view.originY, top, bottom, ahead ? Theme.scrollAheadOneLine : 0);
    }

    // Lays the content out now, for a reader of its sizes right after a
    // change (a layout's sizes are only current after its polish)
    function settle(): void {
        column.ensurePolished();
    }

    Layout.fillWidth: true
    Layout.preferredHeight: implicitHeight
    implicitWidth: column.implicitWidth
    implicitHeight: Math.min(column.implicitHeight, room)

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
            spacing: 0
        }

        ScrollFade {
            flick: view
            ground: root.ground
        }
    }

    // The scroll bar, in the lane
    ScrollLane {
        id: bar

        flick: view
        x: root.width + Math.round((root.lane - width) / 2)
        height: root.height
    }
}

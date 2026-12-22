pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.lib
import qs.theme

// A panel body that isn't a list of rows (a form, notification cards, a menu's rows): a column as tall as
// its content up to `room`, then it scrolls with faded edges and a ScrollLane in the `lane` right of it.
// Only while it scrolls does it clip and take drags and wheel, so otherwise they reach what is under it
// and a focus ring past its edge shows whole.
Item {
    id: root

    default property alias content: column.data
    property alias spacing: column.spacing
    property real room: Infinity
    property real lane: Theme.panelPadding
    property color ground: Theme.sunken
    readonly property alias flick: view
    property alias contentY: view.contentY
    readonly property alias contentHeight: view.contentHeight
    readonly property bool scrolls: bar.scrolls

    // `target`: an item of the content or a y; `ahead` (a move key): Theme.scrollAhead rows past it
    function reveal(target: var, ahead: bool): void {
        let top = target, bottom = target;
        if (typeof target !== "number") {
            top = target.mapToItem(view.contentItem, 0, 0).y;
            bottom = top + target.height;
        }
        view.contentY = Reveal.span(view.contentY, view.height, view.contentHeight, view.originY, top, bottom, ahead ? Theme.scrollAheadOneLine : 0);
    }

    // Lays the content out now: a layout's sizes are only current after its polish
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

    ScrollLane {
        id: bar

        flick: view
        edge: root.width
        lane: root.lane
        height: root.height
    }
}

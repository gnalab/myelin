pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.lib
import qs.theme

// A panel's body that isn't a list of rows (a form open inside a list,
// notification cards; a menu's rows): its content in a column, as tall as
// the content up to `room`, then it scrolls. Scrolling shows itself: the
// cut edges fade into `ground` (ScrollFade), and while the content is taller
// than the box a scroll bar stands in its lane, the `lane` px right of the
// box (the padding of what holds it: Theme.panelPadding in a panel,
// Theme.menuPadding in a menu), centred in it; the box itself doesn't clip
// it. Its thumb follows the pointer while dragged. reveal() brings an item of
// the content (or a y in it) into view, with Theme.scrollAhead rows past it
// for a move key.
Item {
    id: root

    readonly property string piece: "ScrollBox"

    default property alias content: column.data
    property real room: Infinity
    property real lane: Theme.panelPadding
    property color ground: Theme.sunken
    readonly property alias flick: view
    property alias contentY: view.contentY
    readonly property alias contentHeight: view.contentHeight
    // The content is taller than the box: the scroll bar shows
    readonly property bool scrolls: view.contentHeight > view.height + 0.5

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

    Layout.fillWidth: true
    Layout.preferredHeight: implicitHeight
    implicitWidth: column.implicitWidth
    implicitHeight: Math.min(column.implicitHeight, room)

    Flickable {
        id: view

        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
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

    // The scroll bar: the track down the lane, the thumb over it as long as
    // the box's share of the content, where the view is
    Rectangle {
        id: track

        // 3 px; the thumb the ink at .35, .5 under the pointer (design,
        // General rules A): no Theme tokens for them yet
        readonly property int barWidth: Theme.px(3)

        x: root.width + Math.round((root.lane - barWidth) / 2)
        width: barWidth
        height: root.height
        radius: width / 2
        visible: root.scrolls
        color: Theme.track

        Rectangle {
            id: thumb

            readonly property real share: view.contentHeight > 0 ? Math.min(1, view.height / view.contentHeight) : 1
            readonly property real span: Math.max(1, view.contentHeight - view.height)

            width: parent.width
            height: Math.max(width, track.height * share)
            y: (track.height - height) * Math.max(0, Math.min(1, (view.contentY - view.originY) / span))
            radius: width / 2
            color: Qt.alpha(Theme.ink, grab.active || hover.hovered ? 0.5 : 0.35)

            HoverHandler {
                id: hover
            }

            DragHandler {
                id: grab

                property real startY: 0

                target: null
                yAxis.enabled: true
                xAxis.enabled: false
                onActiveChanged: if (active)
                    startY = view.contentY
                onTranslationChanged: {
                    if (!active)
                        return;
                    const room = Math.max(1, track.height - thumb.height);
                    const y = startY + translation.y * thumb.span / room;
                    view.contentY = Math.max(view.originY, Math.min(y, view.originY + thumb.span));
                }
            }
        }
    }
}

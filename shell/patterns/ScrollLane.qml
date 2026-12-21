import QtQuick

import qs.theme

// The scroll bar of a scrolling list or box (`flick`): a track
// Theme.scrollBarWidth wide, the thumb over it as long as the view's share of
// the content, where the view is: the ink at Theme.scrollThumb, under the
// pointer or while dragged Theme.scrollThumbHover (design "General rules" A).
// It shows while the content is taller than the view (`scrolls`); its thumb
// follows the pointer while dragged. Its host places it in its lane, beside
// the view and outside its clip (ScrollBox, ListBox), and gives it the view's
// height.
Rectangle {
    id: root

    readonly property string piece: "ScrollLane"

    required property Flickable flick
    // The content is taller than the view
    readonly property bool scrolls: flick.contentHeight > flick.height + 0.5

    width: Theme.scrollBarWidth
    radius: width / 2
    visible: scrolls
    color: Theme.track

    Rectangle {
        id: thumb

        readonly property real share: root.flick.contentHeight > 0 ? Math.min(1, root.flick.height / root.flick.contentHeight) : 1
        readonly property real span: Math.max(1, root.flick.contentHeight - root.flick.height)

        width: parent.width
        height: Math.max(width, root.height * share)
        y: (root.height - height) * Math.max(0, Math.min(1, (root.flick.contentY - root.flick.originY) / span))
        radius: width / 2
        color: grab.active || hover.hovered ? Theme.scrollThumbHover : Theme.scrollThumb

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
                startY = root.flick.contentY
            onTranslationChanged: {
                if (!active)
                    return;
                const room = Math.max(1, root.height - thumb.height);
                const y = startY + translation.y * thumb.span / room;
                root.flick.contentY = Math.max(root.flick.originY, Math.min(y, root.flick.originY + thumb.span));
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick

import qs.ui.controls
import qs.theme

// A header line that can fold what is under it. With `folds` a click emits `toggled`. While `hovers` the
// pointer shows a hover fill with `radius`, reaching fillLeft/Top/Right/Bottom px past its edges.
Item {
    id: root

    property bool folds: false
    property bool hovers: folds
    property bool open: true
    property real radius: Theme.rowRadius
    property real fillLeft: 0
    property real fillTop: 0
    property real fillRight: 0
    property real fillBottom: 0
    readonly property alias hovered: hover.hovered
    readonly property string chevron: open ? "chevron-down" : "chevron-right"

    signal toggled

    Item {
        x: -root.fillLeft
        y: -root.fillTop
        width: root.width + root.fillLeft + root.fillRight
        height: root.height + root.fillTop + root.fillBottom

        HoverFill {
            radius: root.radius
            color: Theme.hover
            shown: root.hovers && hover.hovered
        }
    }

    HoverHandler {
        id: hover

        enabled: root.hovers
    }

    TapHandler {
        enabled: root.folds
        onTapped: root.toggled()
    }
}

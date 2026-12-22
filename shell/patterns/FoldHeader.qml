pragma ComponentBehavior: Bound

import QtQuick

import qs.controls
import qs.theme

// A header line that can fold what is under it (Section's, a notification group's). With `folds` a click
// emits `toggled`. While `hovers` (by default: where it folds) the pointer on it shows a hover fill with
// `radius`, reaching fillLeft, fillTop, fillRight and fillBottom px past its edges. `chevron` is the glyph
// for `open` (down) or folded (right). Its children lie over the fill.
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

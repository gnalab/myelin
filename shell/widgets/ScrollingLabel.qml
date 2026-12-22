pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// One line of the island's text (a Label) that scrolls while it is cut
// short, so it can be read in full: it waits Theme.scrollPause at the start,
// moves left at Theme.scrollSpeed until its end shows, waits again, moves
// back, and starts over. Text, font or width changing, or it stopping (the
// pointer leaving), take it back to the start, waiting first.
// When it scrolls (`scrolls`) follows its `fit` (Label's kinds; "title" by
// default):
//   "title"            on its own ("auto")
//   "name", "label"    while the pointer is on it or `hot` (its row is
//                      selected by the keys) ("hover")
//   "path", "value", "action"   never ("off"): a path stays cut in the
//                      middle, a value and an action are never cut
// island.motion caps it: "reduced" makes "auto" act as "hover", "off" stops
// it; else it stands still and is cut short like a Label. Only while it is
// visible.
// `text`, `color`, `font`, `role`, `tone`, `fit`: the Label's. `truncated`:
// the text is wider than the item. `scrolling`: it scrolls now. `offset`:
// how far it has moved left (0, or less).
Item {
    id: root

    readonly property string piece: "ScrollingLabel"

    property alias text: label.text
    property alias color: label.color
    property alias font: label.font
    property alias role: label.role
    property alias tone: label.tone
    property alias fit: label.fit
    // Its row is selected by the keys: scrolls like under the pointer
    property bool hot: false
    // "auto", "hover" or "off", from the fit (see above)
    readonly property string scrolls: fit === "title" ? "auto" : fit === "name" || fit === "label" ? "hover" : "off"
    // The text's own width against the item's (never Text.truncated: the
    // elide that follows `scrolling` would flip it)
    readonly property bool truncated: label.implicitWidth > width
    readonly property bool scrolling: truncated && visible && (scrolls === "auto" && Theme.textScroll || scrolls !== "off" && Theme.motion !== "off" && (hover.hovered || hot))
    readonly property real offset: label.x
    // How far the end lies past the right edge
    readonly property real overflow: Math.max(0, label.implicitWidth - width)

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight
    clip: true

    // Back to the start, then on again if it should scroll; the animation
    // reads its distance and durations when it starts
    function restart(): void {
        cycle.stop();
        label.x = 0;
        if (scrolling)
            cycle.start();
    }

    onScrollingChanged: Qt.callLater(restart)
    onTextChanged: Qt.callLater(restart)
    onOverflowChanged: Qt.callLater(restart)
    Component.onCompleted: Qt.callLater(restart)

    HoverHandler {
        id: hover

        enabled: root.scrolls !== "off"
    }

    Label {
        id: label

        width: root.scrolling ? implicitWidth : root.width
        fit: "title"
    }

    // Whole while it moves; else cut as its fit says
    Binding {
        target: label
        property: "elide"
        value: Text.ElideNone
        when: root.scrolling
    }

    SequentialAnimation {
        id: cycle

        loops: Animation.Infinite

        PauseAnimation {
            duration: Theme.scrollPause
        }

        NumberAnimation {
            target: label
            property: "x"
            to: -root.overflow
            duration: Math.round(1000 * root.overflow / Theme.scrollSpeed)
        }

        PauseAnimation {
            duration: Theme.scrollPause
        }

        NumberAnimation {
            target: label
            property: "x"
            to: 0
            duration: Math.round(1000 * root.overflow / Theme.scrollSpeed)
        }
    }
}

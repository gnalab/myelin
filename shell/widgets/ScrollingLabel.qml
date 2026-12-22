pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// A Label that scrolls while cut short: waits Theme.scrollPause, moves to its end at Theme.scrollSpeed,
// waits, moves back, repeats; a change of text, font or width, or stopping, returns it to the start.
// By `fit`: "title" scrolls on its own, "name" and "label" while hovered or `hot`, the rest never.
// island.motion "reduced" makes on-its-own act as hover, "off" stops it. Only while visible.
Item {
    id: root

    property alias text: label.text
    property alias color: label.color
    property alias font: label.font
    property alias role: label.role
    property alias tone: label.tone
    property alias fit: label.fit
    // Its row is selected by the keys
    property bool hot: false
    readonly property string scrolls: fit === "title" ? "auto" : fit === "name" || fit === "label" ? "hover" : "off"
    // Not Text.truncated: the elide that follows `scrolling` would flip it
    readonly property bool truncated: label.implicitWidth > width
    readonly property bool scrolling: truncated && visible && (scrolls === "auto" && Theme.textScroll || scrolls !== "off" && Theme.motion !== "off" && (hover.hovered || hot))
    readonly property real offset: label.x
    // How far the end lies past the right edge
    readonly property real overflow: Math.max(0, label.implicitWidth - width)

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight
    clip: true

    // Back to the start, then on again; the animation reads its distance and durations when it starts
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

pragma ComponentBehavior: Bound

import QtQuick

import qs.theme
import qs.widgets

// One dock icon: a dockItemSize square (hit target and hover disc), the glyph in the middle. A left click
// opens or closes its state, other buttons do nothing. The open one has no disc (the frame's tab is its
// highlight) and an accent glyph. Hovered, it names its state in the caption slot.
Item {
    id: root

    required property string icon
    required property string mode
    // For the caption
    property string title: ""
    property color color: Theme.inkDim
    // Hidden at 0, 99+ at most
    property int count: 0
    // Counts up when the count should catch the eye: the badge pulses once
    property int pulses: 0

    readonly property bool open: IslandState.mode === mode
    // Set by Dock, for the tab
    property real centreInDock: 0
    // Centring rounds the glyph to whole px (alignWhenCentered), so it can sit half a px off the centre
    readonly property real glyphCentre: glyph.x + glyph.width / 2

    readonly property bool discShown: !open && hover.hovered
    readonly property bool pressed: tap.pressed

    implicitWidth: Theme.dockItemSize
    implicitHeight: Theme.dockItemSize

    // In at once, out over quickDuration: started here, since a Behavior would read a duration bound to
    // discShown before it changes
    onDiscShownChanged: {
        discOut.stop();
        if (discShown)
            disc.opacity = 1;
        else
            discOut.start();
    }

    onPulsesChanged: if (Theme.pulseDuration > 0)
        pulse.restart()

    Rectangle {
        id: disc

        anchors.fill: parent
        radius: width / 2
        color: Theme.hover
        opacity: 0
    }

    Rectangle {
        anchors.fill: parent
        visible: root.pressed
        radius: width / 2
        color: Theme.pressShade
    }

    NumberAnimation {
        id: discOut

        target: disc
        property: "opacity"
        to: 0
        duration: Theme.quickDuration
    }

    Icon {
        id: glyph

        anchors.centerIn: parent
        width: Theme.dockIconSize
        height: Theme.dockIconSize
        name: root.icon
        color: root.open ? Theme.accentInk : root.color
    }

    // Its right edge stays put, so a wider count ("99+") grows over its own glyph, not into the next icon
    Rectangle {
        id: badgeDot

        visible: root.count > 0
        x: glyph.x + glyph.width + Theme.gap - width
        y: glyph.y - Theme.gapSmall
        width: Math.max(Theme.badgeSize, badge.implicitWidth + Theme.gapSmall)
        height: Theme.badgeSize
        radius: height / 2
        color: Theme.accent

        Label {
            id: badge

            anchors.centerIn: parent
            text: root.count > 99 ? "99+" : root.count
            color: Theme.inkOnAccent
            tabular: true
            font.pixelSize: Theme.badgeFontSize
            font.weight: Font.Bold
        }
    }

    // 1 -> 1.3 -> 1 over pulseDuration
    SequentialAnimation {
        id: pulse

        NumberAnimation {
            target: badgeDot
            property: "scale"
            to: 1.3
            duration: Theme.pulseDuration / 2
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: badgeDot
            property: "scale"
            to: 1
            duration: Theme.pulseDuration / 2
            easing.type: Easing.InOutCubic
        }
    }

    HoverHandler {
        id: hover
    }

    CaptionSource {
        hovered: hover.hovered
        icon: root.icon
        name: root.title
    }

    TapHandler {
        id: tap

        property int pressSerial: -1

        // Released after a close (Escape) that came while it was held: nothing
        onPressedChanged: if (pressed)
            pressSerial = IslandState.closeSerial
        onTapped: if (pressSerial === IslandState.closeSerial)
            IslandState.togglePanel(root.mode)
    }
}

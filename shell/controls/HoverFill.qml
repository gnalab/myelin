pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// The hover fill of a control or row: covers its parent (give it the
// parent's radius) and fades in over Theme.hoverIn while `shown`, out over
// Theme.hoverOut. Its colour is the ink's hover level (Theme.lift, .06),
// and the press shade while `pressed` (Theme.pressShade): the five states of
// every control (design "Scales", Fills); a row or a control with a fill of
// its own sets `color`. The animation is started by hand: a Behavior whose
// duration is bound to the direction reads the duration from before the
// change.
Rectangle {
    id: root

    readonly property string piece: "HoverFill"

    property bool shown: false
    property bool pressed: false

    anchors.fill: parent
    opacity: 0
    color: pressed ? Theme.pressShade : Theme.lift

    onShownChanged: {
        fade.stop();
        fade.to = shown ? 1 : 0;
        fade.duration = shown ? Theme.hoverIn : Theme.hoverOut;
        fade.start();
    }
    Component.onCompleted: opacity = shown ? 1 : 0

    NumberAnimation {
        id: fade

        target: root
        property: "opacity"
    }
}

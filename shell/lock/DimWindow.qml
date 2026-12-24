pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.settings
import qs.theme

// One monitor's idle dim: an overlay layer surface ("myelin-dim") that fades to idle.dimOpacity black while
// `dimmed` and back on the first input, each from where it is; `hole` stays bright. Takes no input; IdleDim
// creates one per monitor and removes it once it has brightened.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    property bool dimmed: false
    // The island while the countdown peeks
    property rect hole: Qt.rect(0, 0, 0, 0)

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "myelin-dim"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Clicks and the pointer reach the windows below (and count as activity)
    mask: Region {}

    DimShade {
        id: shade

        anchors.fill: parent
        hole: root.hole
        opacity: 0
    }

    // Explicit animations: a Behavior would read the duration of the state it leaves
    NumberAnimation {
        id: darken

        target: shade
        property: "opacity"
        to: Settings.values.idle.dimOpacity
        duration: Theme.idleDimDuration
    }

    NumberAnimation {
        id: brighten

        target: shade
        property: "opacity"
        to: 0
        duration: Theme.idleLiftDuration
        easing.type: Easing.OutCubic
    }

    function follow(): void {
        if (dimmed) {
            brighten.stop();
            darken.restart();
        } else {
            darken.stop();
            brighten.restart();
        }
    }

    onDimmedChanged: follow()
    Component.onCompleted: follow()
}

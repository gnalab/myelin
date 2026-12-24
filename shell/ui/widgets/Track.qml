pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// A pill-shaped track with its filled part, `value` 0..1 (clamped); `animated`: a new value glides
Rectangle {
    id: root

    property real value: 0
    property color fillColor: Theme.accent
    property bool animated: false

    // Standing alone (a progress in a row's end slot) trackWidth long; a slider, a seek bar or a row's track
    // under its texts give it their width
    implicitWidth: Theme.trackWidth
    implicitHeight: Theme.trackHeight
    radius: height / 2
    color: Theme.track

    Rectangle {
        width: parent.width * Math.max(0, Math.min(1, root.value))
        height: parent.height
        radius: height / 2
        color: root.fillColor

        Behavior on width {
            enabled: root.animated

            NumberAnimation {
                duration: Theme.quickDuration
                easing.type: Easing.OutCubic
            }
        }
    }
}

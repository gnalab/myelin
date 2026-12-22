pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// A thin track and its filled part, `value` 0..1 of it (clamped): a slider's,
// a seek bar's or a progress bar's. A pill (its corners half its height, the
// fill's too), on the ink's track level (Theme.track). `animated`: a new
// value moves the fill over Theme.quickDuration instead of at once (a level
// peek's repeat keys).
Rectangle {
    id: root

    readonly property string piece: "Track"

    property real value: 0
    property color fillColor: Theme.accent
    property bool animated: false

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

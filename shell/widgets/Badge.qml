pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// A count on an icon (`over`, its sibling): an accent pill in the badge role, its right edge Theme.lineGap past
// the icon's and Theme.badgeRise over its top, so a wider count ("99+") grows over the icon, not past it.
// Hidden at 0, 99+ at most; `pulses` counting up pulses it once (1 -> 1.3 -> 1 over Theme.pulseDuration).
Rectangle {
    id: root

    property int count: 0
    property int pulses: 0
    property Item over: null

    anchors.right: over?.right
    anchors.rightMargin: over !== null ? -Theme.lineGap : 0
    anchors.top: over?.top
    anchors.topMargin: over !== null ? -Theme.badgeRise : 0
    visible: count > 0
    implicitWidth: Math.max(Theme.badgeSize, label.implicitWidth + Theme.badgeRoom)
    implicitHeight: Theme.badgeSize
    radius: height / 2
    color: Theme.accent

    onPulsesChanged: if (Theme.pulseDuration > 0)
        pulse.restart()

    Label {
        id: label

        anchors.centerIn: parent
        text: root.count > 99 ? "99+" : root.count
        role: "badge"
        tabular: true
    }

    SequentialAnimation {
        id: pulse

        NumberAnimation {
            target: root
            property: "scale"
            to: 1.3
            duration: Theme.pulseDuration / 2
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root
            property: "scale"
            to: 1
            duration: Theme.pulseDuration / 2
            easing.type: Easing.InOutCubic
        }
    }
}

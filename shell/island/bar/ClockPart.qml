import QtQuick

import qs.island
import qs.services
import qs.widgets

// The clock (clock.bar); the caption gives the long date and the week. On
// a bar at its limit it elides to the room its zone leaves it (maxWidth),
// after the tray has folded: the gap between the zones stays.
BarPart {
    id: root

    implicitWidth: clock.implicitWidth
    implicitHeight: clock.implicitHeight

    Label {
        id: clock

        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.max(0, Math.min(Math.ceil(implicitWidth), root.maxWidth))
        text: Clock.bar
        tabular: true
        font.weight: Font.DemiBold

        HoverHandler {
            id: clockHover
        }

        CaptionSource {
            hovered: clockHover.hovered
            name: Clock.longDate
            detail: "week " + Clock.week
        }
    }
}

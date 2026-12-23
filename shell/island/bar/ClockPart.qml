pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.services
import qs.widgets

// The clock (clock.bar); its caption is the long date and the week. At the bar's limit it elides to
// maxWidth (after the tray folded) and takes only that width.
BarPart {
    id: root

    naturalWidth: clock.implicitWidth
    implicitWidth: Math.max(0, Math.min(naturalWidth, maxWidth))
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

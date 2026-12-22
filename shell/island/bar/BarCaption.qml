pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.island
import qs.theme
import qs.widgets

// The caption slot (Caption): icon, name (ink) and " · detail" (dim) at
// the bar's font size, centred in `room`. The detail is a value (a count, a
// time, a state: Label fit "value"), whole; the name gives way to it and
// elides to what is left. Shown while `shown`, cross-fading.
Item {
    id: caption

    // The room between the side zones (BarView)
    property real room: 0
    property bool shown: false

    // Tray icons are images; everything else is a Lucide name
    readonly property bool image: /^(image|file|qrc|https?):|^\//.test(Caption.icon)
    readonly property real iconRoom: Caption.icon === "" ? 0 : Theme.iconSize + Theme.gap

    width: room
    opacity: shown ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.captionFade
            easing.type: Easing.Linear
        }
    }

    // The width it draws, for the synth's mask (one bar: one Binding)
    Binding {
        target: Caption
        property: "contentWidth"
        value: captionRow.width
    }

    Row {
        id: captionRow

        anchors.centerIn: parent

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: Caption.icon !== "" && !caption.image
            name: caption.image ? "" : Caption.icon
        }

        IconImage {
            anchors.verticalCenter: parent.verticalCenter
            visible: Caption.icon !== "" && caption.image
            implicitSize: Theme.iconSize
            source: caption.image ? Caption.icon : ""
            asynchronous: true
        }

        Item {
            visible: Caption.icon !== ""
            width: Theme.gap
            height: 1
        }

        Label {
            id: captionName

            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, Math.min(Math.ceil(implicitWidth), caption.room - caption.iconRoom - captionValue.width))
            // App titles, tooltips and workspace names come from outside:
            // never render them as markup
            textFormat: Text.PlainText
            text: Caption.name
        }

        // Whole; only a detail wider than the whole room is cut to it
        Label {
            id: captionValue

            anchors.verticalCenter: parent.verticalCenter
            visible: Caption.detail !== ""
            width: visible ? Math.max(0, Math.min(Math.ceil(implicitWidth), caption.room - caption.iconRoom)) : 0
            textFormat: Text.PlainText
            text: " · " + Caption.detail
            fit: Math.ceil(implicitWidth) > caption.room - caption.iconRoom ? "name" : "value"
            color: Theme.inkDim
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.island
import qs.theme
import qs.ui.widgets

// The caption slot: icon, name (ink) and " · detail" (dim), centred in `room`. The detail is a value, kept
// whole; the name elides to what is left. Cross-fades while `shown`.
Item {
    id: caption

    // Between the side zones
    property real room: 0
    property bool shown: false

    // Tray icons are images; everything else is a Lucide name
    readonly property bool image: /^(image|file|qrc|https?):|^\//.test(Caption.icon)
    readonly property real iconRoom: Caption.icon === "" ? 0 : Theme.iconSize + Theme.lineGap

    width: room
    opacity: shown ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.captionFade
            easing.type: Easing.Linear
        }
    }

    // For the synth's mask (one bar: one Binding)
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
            width: Theme.lineGap
            height: 1
        }

        Label {
            id: captionName

            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, Math.min(Math.ceil(implicitWidth), caption.room - caption.iconRoom - captionValue.width))
            // App titles, tooltips and workspace names come from outside: never markup
            textFormat: Text.PlainText
            text: Caption.name
        }

        // Only a detail wider than the whole room is cut to it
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

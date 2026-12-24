pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets

import qs.theme

// A notification's picture, a row's lead (Theme.rowIconSize, rounded smallRadius) wherever it shows: its image,
// else its app's themed icon, else a kind glyph (battery for power daemons, Bluetooth's, else a bell).
// `fallback` false: the image or nothing, the room kept.
Item {
    id: root

    // file:// or Quickshell's image-data URL
    property string image: ""
    property string icon: ""
    property string app: ""
    property bool fallback: true
    property int size: Theme.rowIconSize
    property int radius: Theme.smallRadius

    readonly property string iconSource: icon !== "" ? Quickshell.iconPath(icon, true) : ""
    readonly property bool pictureShown: image !== "" && picture.status === Image.Ready
    readonly property string glyph: /power|battery/i.test(app) ? "battery" : /bluetooth|blueman|bluez/i.test(app) ? "bluetooth" : "bell"

    implicitWidth: size
    implicitHeight: size

    // Only rounded corners need ClippingRectangle's shader
    ClippingRectangle {
        id: rounded

        anchors.fill: parent
        visible: root.radius > 0 && root.pictureShown
        radius: root.radius
        color: "transparent"
    }

    Image {
        id: picture

        parent: root.radius > 0 ? rounded.contentItem : root
        anchors.fill: parent
        visible: root.pictureShown
        source: root.image
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    IconImage {
        anchors.fill: parent
        visible: root.fallback && !root.pictureShown && root.iconSource !== ""
        source: root.iconSource
        asynchronous: true
    }

    Icon {
        anchors.centerIn: parent
        visible: root.fallback && !root.pictureShown && root.iconSource === ""
        name: root.glyph
    }
}

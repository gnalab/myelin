pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.theme

// A picture in a frame with a 1 px hairline inside it: `source` cropped to fill, decoded asynchronously at
// twice the frame's size. `size` picks the corners: "small", "large" (default) or "person" (round, with
// `initial` on the accent disc while there is no picture). The frame's fill shows until the picture
// fades in (`loaded`). A view's `radius` wins over the size's.
ClippingRectangle {
    id: root

    property alias source: image.source
    property string size: "large"
    property string initial: ""
    property int initialSize: Theme.titleFontSize
    readonly property bool loaded: image.status === Image.Ready

    radius: size === "person" ? Math.min(width, height) / 2 : size === "small" ? Theme.smallRadius : Theme.rowRadius
    color: size === "person" && !loaded && initial !== "" ? Theme.accent : Theme.hover
    border.width: 1
    border.color: Theme.hairline

    Label {
        anchors.centerIn: parent
        visible: root.size === "person" && !root.loaded && root.initial !== ""
        text: root.initial
        textFormat: Text.PlainText
        color: Theme.inkOnAccent
        font.pixelSize: root.initialSize
        font.weight: Font.Bold
    }

    Image {
        id: image

        anchors.fill: parent
        opacity: root.loaded ? 1 : 0
        sourceSize: Qt.size(2 * root.width, 2 * root.height)
        asynchronous: true
        fillMode: Image.PreserveAspectCrop

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.fadeInDuration
            }
        }
    }
}

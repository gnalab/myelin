pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.theme

// A picture in a frame with a 1 px hairline border, the border inside the
// frame's size: `source` cropped to fill it, decoded asynchronously at twice
// the frame's size (not the file's full size). `size` picks its corners:
// "small" (a thumbnail, 32 px and under: Theme.smallRadius), "large" (a
// cover, a preview, a wallpaper's frame: Theme.rowRadius; the default) or
// "person" (an avatar: round). Every picture loads, fades in and falls back
// the same way: the frame's fill shows while there is no picture (none,
// still loading, or it failed), the picture fades in over it once it is
// there; a person without one shows `initial` (at `initialSize`) on the
// accent disc. `loaded`: the picture is there. The frame's
// size is the user's (Theme.thumb*, Theme.preview*); `radius` set by a view
// wins over its size's.
ClippingRectangle {
    id: root

    readonly property string piece: "Picture"

    property alias source: image.source
    property string size: "large"
    // A person's initial, shown without a picture, and its size
    property string initial: ""
    property int initialSize: Theme.titleFontSize
    // The picture is there (loaded)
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

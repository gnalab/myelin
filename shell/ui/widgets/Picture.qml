pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.theme

import "../../lib/LockUnit.js" as LockUnit

// A picture in a frame with a 1 px hairline inside: `source` cropped to fill, decoded asynchronously at twice
// the frame's size. `kind`: "small" (Theme.thumbWidth by thumbHeight), "large" (default; Theme.previewHeight
// high, `aspect` times that wide) or "person" (the lock's user: round, Theme.lockAvatarSize in the lock
// surface's unit, LockUnit.js; `initial` on the accent disc while there is no picture). The frame's fill shows
// until the picture fades in. A view's `radius` wins.
ClippingRectangle {
    id: root

    property alias source: image.source
    property string kind: "large"
    // A large picture's width over its height
    property real aspect: 1
    property string initial: ""
    readonly property bool loaded: image.status === Image.Ready
    readonly property int personSize: kind === "person" ? Theme.lockPx(Theme.lockAvatarSize, LockUnit.of(root)) : 0

    implicitWidth: kind === "small" ? Theme.thumbWidth : kind === "large" ? Math.round(Theme.previewHeight * aspect) : personSize
    implicitHeight: kind === "small" ? Theme.thumbHeight : kind === "large" ? Theme.previewHeight : personSize
    radius: kind === "person" ? Math.min(width, height) / 2 : kind === "small" ? Theme.smallRadius : Theme.rowRadius
    color: kind === "person" && !loaded && initial !== "" ? Theme.accent : Theme.hover
    border.width: 1
    border.color: Theme.hairline

    Label {
        anchors.centerIn: parent
        visible: root.kind === "person" && !root.loaded && root.initial !== ""
        text: root.initial
        textFormat: Text.PlainText
        role: "lockInitial"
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

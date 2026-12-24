pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.lib
import qs.theme
import qs.ui.widgets

// A strip of pictures (`items`: { path, name }): the `selected` one large in the middle at `aspect`, its
// neighbours smaller and dimmed, placed from `position` (in frames, fractional while sliding). The frames have
// only ringRoom above and below; under them, groupGap down, the caption line (the selected name and "n / N",
// rowPadding at its sides). `line`: items alone on a centred line above, groupGap above the frames. `empty`:
// what stands in the frames' and caption's place while there are no items (an EmptyState standing for
// `frames`). The frames fit the strip's width and `room` (the most height it takes, its lines included); each
// loads its picture only within `near` frames of the selection, decoded at twice the middle frame's size, so
// moving finds them in Qt's cache. A click on a frame emits `tapped`, the wheel `wheeled`. A focus scope.
FocusScope {
    id: root

    property var items: []
    property int selected: 0
    property real position: 0
    property real aspect: 16 / 9
    property real room: Infinity
    property alias line: lineSlot.data
    property alias empty: emptySlot.data
    readonly property Item frames: strip
    readonly property int near: 3

    readonly property bool lineShown: lineSlot.implicitHeight > 0
    readonly property real frameRoom: Math.max(0, room - caption.implicitHeight - Theme.groupGap - 2 * Theme.ringRoom - (lineShown ? lineSlot.implicitHeight + Theme.groupGap : 0))
    readonly property real frameMaxWidth: Math.max(0, width - 6 * Theme.wallpaperGap)
    // Landscape: the standard height; portrait: as high as a landscape frame is wide
    readonly property real naturalWidth: aspect >= 1 ? Theme.wallpaperFrameWidth * 9 / 16 * aspect : Theme.wallpaperFrameWidth * aspect
    readonly property real frameScale: Math.min(1, frameMaxWidth / naturalWidth, frameRoom * aspect / naturalWidth)
    readonly property int frameWidth: Math.round(naturalWidth * frameScale)
    readonly property int frameHeight: Math.min(Math.round(frameWidth / aspect), Math.floor(frameRoom))
    readonly property int sideWidth: Math.round(frameWidth * Theme.wallpaperSideWidth / Theme.wallpaperFrameWidth)
    // Centre distances: middle to neighbour, then between neighbours
    readonly property real firstStep: (frameWidth + sideWidth) / 2 + Theme.wallpaperGap
    readonly property real step: sideWidth + Theme.wallpaperGap

    signal tapped(index: int)
    signal wheeled(event: var)

    function offsetAt(t: real): real {
        const a = Math.abs(t);
        return Math.sign(t) * (a <= 1 ? a * firstStep : firstStep + (a - 1) * step);
    }

    Layout.fillWidth: true
    implicitHeight: column.implicitHeight

    component Frame: ClippingRectangle {
        id: frame

        required property int index
        readonly property var image: root.items[index] ?? null
        // Frames from the middle (fractional while sliding); `side` 0 middle to 1 neighbour
        readonly property real t: index - root.position
        readonly property real side: Math.min(1, Math.abs(t))
        readonly property bool middle: index === root.selected

        x: (strip.width - width) / 2 + root.offsetAt(t)
        y: (strip.height - height) / 2
        width: root.frameWidth + (root.sideWidth - root.frameWidth) * side
        height: Math.round(width / root.aspect)
        // Past the neighbours a frame fades out (gone at two), so none shows cut at the edges
        visible: Math.abs(t) < 2
        opacity: (1 + (Theme.wallpaperSideOpacity - 1) * side) * Math.min(1, 2 - Math.abs(t))
        radius: Theme.pictureRadius
        color: Theme.hover
        border.width: middle ? Theme.selectedBorder : 1
        border.color: middle ? Theme.accentInk : Theme.fillSubtle

        Image {
            anchors.fill: parent
            visible: status === Image.Ready
            source: frame.image && Math.abs(frame.index - root.selected) <= root.near ? Paths.url(frame.image.path) : ""
            sourceSize: Qt.size(2 * root.frameWidth, 2 * root.frameHeight)
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
        }

        TapHandler {
            onTapped: root.tapped(frame.index)
        }
    }

    ColumnLayout {
        id: column

        width: root.width
        spacing: 0

        RowLayout {
            id: lineSlot

            Layout.fillWidth: false
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: root.width
            spacing: Theme.lineGap
        }

        Item {
            id: strip

            Layout.fillWidth: true
            Layout.topMargin: root.lineShown ? Theme.groupGap : 0
            implicitHeight: root.frameHeight + 2 * Theme.ringRoom
            visible: root.items.length > 0
            clip: true

            Repeater {
                model: root.items.length

                Frame {}
            }

            WheelHandler {
                target: null
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => root.wheeled(event)
            }
        }

        RowLayout {
            id: caption

            Layout.fillWidth: true
            Layout.topMargin: Theme.groupGap
            Layout.leftMargin: Theme.rowPadding
            Layout.rightMargin: Theme.rowPadding
            visible: root.items.length > 0
            spacing: Theme.lineGap

            Label {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                fit: "path"
                text: root.items[root.selected]?.name ?? ""
            }

            Label {
                role: "secondary"
                fit: "value"
                tabular: true
                text: `${root.selected + 1} / ${root.items.length}`
            }
        }

        ColumnLayout {
            id: emptySlot

            Layout.fillWidth: true
            Layout.topMargin: root.lineShown ? Theme.groupGap : 0
            visible: root.items.length === 0
            spacing: 0
        }
    }
}

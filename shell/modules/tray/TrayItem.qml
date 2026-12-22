pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Services.SystemTray
import Quickshell.Widgets

import qs.island
import qs.services
import qs.theme

// Tray icon: left click activates, middle click secondary-activates, right click opens TrayMenu,
// the wheel scrolls the item. Hover shows a caption. Under tray.tint it is drawn in `tint`, except
// under the pointer and while it needs attention (then also an accent dot).
Item {
    id: root

    required property SystemTrayItem item
    required property color tint

    readonly property bool attention: Tray.needsAttention(item)
    // Never under the software renderer (gallery offscreen): it draws no shaders and the effect
    // would leave the icon blank
    readonly property bool tinted: Settings.values.tray.tint !== "color" && !hover.hovered && !attention && GraphicsInfo.api !== GraphicsInfo.Software

    implicitWidth: Theme.trayIconSize
    implicitHeight: Theme.trayIconSize

    IconImage {
        id: icon

        anchors.fill: parent
        source: root.item.icon
        asynchronous: true
        // While tinted only the effect's source
        visible: !root.tinted
    }

    // Colorization alone: MultiEffect applies saturation after it, so saturation -1 would turn
    // every tint grey. A sibling of the hidden icon, not a layer.effect.
    MultiEffect {
        anchors.fill: icon
        source: icon
        visible: root.tinted
        saturation: 0
        colorization: 1
        colorizationColor: root.tint
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        anchors.topMargin: Theme.gapTight
        visible: root.attention
        width: Theme.attentionDot
        height: width
        radius: width / 2
        color: Theme.accentInk
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -Theme.hitMargin
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton && !root.item.onlyMenu)
                root.item.activate();
            else if (mouse.button === Qt.MiddleButton)
                root.item.secondaryActivate();
            else
                menu.open();
        }
    }

    // Raw deltas (120 per notch); a WheelHandler takes one orientation, so one each
    WheelHandler {
        target: null
        margin: Theme.hitMargin
        orientation: Qt.Vertical
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => root.item.scroll(event.angleDelta.y, false)
    }
    WheelHandler {
        target: null
        margin: Theme.hitMargin
        orientation: Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => root.item.scroll(event.angleDelta.x, true)
    }

    HoverHandler {
        id: hover

        margin: Theme.hitMargin
    }

    CaptionSource {
        hovered: hover.hovered
        icon: root.item.icon
        name: Tray.nameOf(root.item)
        detail: Tray.detailOf(root.item)
    }

    TrayMenu {
        id: menu

        item: root.item
    }
}

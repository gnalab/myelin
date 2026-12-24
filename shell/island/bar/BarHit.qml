pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// A bar target's hit area: its parent and Theme.hitMargin around it (every BarPart's own; the tray's icons and
// chip each have one). Hover always; a tap of `buttons` while `tappable`; with `wheels` the wheel, raw, one
// handler per orientation (a WheelHandler takes one).
Item {
    id: root

    property bool tappable: false
    property int buttons: Qt.LeftButton
    property bool wheels: false
    readonly property bool hovered: hover.hovered

    signal tapped(button: int)
    signal wheeled(event: WheelEvent, horizontal: bool)

    anchors.fill: parent

    HoverHandler {
        id: hover

        margin: Theme.hitMargin
    }

    TapHandler {
        enabled: root.tappable
        margin: Theme.hitMargin
        acceptedButtons: root.buttons
        onTapped: (point, button) => root.tapped(button)
    }

    WheelHandler {
        target: null
        enabled: root.wheels
        margin: Theme.hitMargin
        orientation: Qt.Vertical
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => root.wheeled(event, false)
    }

    WheelHandler {
        target: null
        enabled: root.wheels
        margin: Theme.hitMargin
        orientation: Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => root.wheeled(event, true)
    }
}

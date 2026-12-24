pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.SystemTray

import qs.island
import qs.island.bar
import qs.services
import qs.widgets

// A tray item's icon (TrayIcon): left click activates, middle click secondary-activates, right click opens
// TrayMenu, the wheel scrolls (raw deltas, 120 per notch). Under tray.tint drawn in `tint`, except under the
// pointer and while it needs attention.
TrayIcon {
    id: root

    required property SystemTrayItem item

    source: item.icon
    attention: Tray.needsAttention(item)
    tinted: Settings.values.tray.tint !== "color" && !hit.hovered && !attention

    BarHit {
        id: hit

        tappable: true
        buttons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        wheels: true
        onTapped: button => {
            if (button === Qt.LeftButton && !root.item.onlyMenu)
                root.item.activate();
            else if (button === Qt.MiddleButton)
                root.item.secondaryActivate();
            else
                menu.open();
        }
        onWheeled: (event, horizontal) => root.item.scroll(horizontal ? event.angleDelta.x : event.angleDelta.y, horizontal)
    }

    CaptionSource {
        hovered: hit.hovered
        icon: root.item.icon
        name: Tray.nameOf(root.item)
        detail: Tray.detailOf(root.item)
    }

    TrayMenu {
        id: menu

        item: root.item
    }
}

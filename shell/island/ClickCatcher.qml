pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

// While a state is pinned (or the menu shows), a transparent surface over a whole monitor: a press on it
// closes the island (or only the menu), and doesn't reach the window below. Neither niri nor Hyprland tells
// a layer surface about clicks elsewhere. The main monitor's catcher has holes for the island and its
// menu. Unmapped at rest and while a window the panel opened has the keyboard (it would get no click).
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    // In this surface's coordinates; 0 size: no hole
    property int holeX: 0
    property int holeY: 0
    property int holeWidth: 0
    property int holeHeight: 0
    // IslandState.menuRect; empty: none
    property rect menuHole: Qt.rect(0, 0, 0, 0)

    // Right before close(), so a handler runs before what reacts to the close (Focus's way back)
    signal closing

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    color: "transparent"
    visible: (IslandState.pinned || IslandState.menuShown) && !(IslandState.body?.lendsKeyboard ?? false)

    exclusionMode: ExclusionMode.Ignore

    // Same layer as the island; with the hole, which one is on top doesn't matter
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "myelin-catcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {
        item: area

        Region {
            x: root.holeX
            y: root.holeY
            width: root.holeWidth
            height: root.holeHeight
            intersection: Intersection.Subtract
        }

        Region {
            x: root.menuHole.x
            y: root.menuHole.y
            width: root.menuHole.width
            height: root.menuHole.height
            intersection: Intersection.Subtract
        }
    }

    MouseArea {
        id: area

        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        // With the menu open, the press only closes the menu
        onPressed: {
            if (IslandState.menuShown) {
                IslandState.closeMenu();
                return;
            }
            root.closing();
            IslandState.close();
        }
    }
}

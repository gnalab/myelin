pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services
import qs.theme

// The island's layer surface on the main monitor: full output width, as tall as the largest state. Its size
// changes only with the output or the settings; only the island inside moves and takes input.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    anchors.top: true
    anchors.left: true
    anchors.right: true
    implicitHeight: Theme.surfaceHeight
    color: "transparent"

    // For the sizes Theme takes from the output
    Binding {
        target: Theme
        property: "outputWidth"
        // qmllint disable missing-property
        value: root.screen ? root.screen.width : 0
        // qmllint enable missing-property
    }
    Binding {
        target: Theme
        property: "outputHeight"
        // qmllint disable missing-property
        value: root.screen ? root.screen.height : 0
        // qmllint enable missing-property
    }
    // The wallpaper source's image is this output's wallpaper
    Binding {
        target: Matugen
        property: "outputName"
        // qmllint disable missing-property
        value: root.screen ? root.screen.name : ""
        // qmllint enable missing-property
    }

    // Reserves nothing; everything hovers over windows
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "myelin"
    // A pinned state and the menu take the keyboard (niri and Hyprland binds still fire); not while a window
    // the panel opened has it (body.lendsKeyboard: a file chooser)
    WlrLayershell.keyboardFocus: !body.lendsKeyboard && (IslandState.pinned || body.wantsKeyboard || IslandState.menuShown) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Empty while hidden over a fullscreen window or lending the keyboard. The menu (it may reach past the hit
    // area) joins as a rect bound to its numbers, not to an item: a Region's item follows only that item's own
    // geometry, not a parent's move.
    mask: Region {
        item: IslandState.hidden || body.lendsKeyboard ? null : hitArea

        Region {
            x: IslandState.menuRect.x
            y: IslandState.menuRect.y
            width: IslandState.menuRect.width
            height: IslandState.menuRect.height
        }
    }

    // Off the island a pinned state closes on its own, unless something still waits for the user (a text
    // field, a source's request, a menu, a window the panel opened). Never with island.closeDelay 0.
    readonly property bool autoClose: Settings.values.island.closeDelay > 0 && IslandState.pinned && !hover.hovered && !body.wantsKeyboard && !body.lendsKeyboard && !Peeks.holdsIsland && !IslandState.menuShown

    // The island plus the gap above it when it floats, so the pointer can come from the top edge. While the
    // panel lends the keyboard (a file chooser may open under the island) it is opacity 0 (not `visible`,
    // which would take the focus from a form's field), masked out and without keyboard; the surface stays
    // mapped and IslandState doesn't change, so the panel shows again as it was.
    Item {
        id: hitArea

        anchors.horizontalCenter: parent.horizontalCenter
        opacity: body.lendsKeyboard ? 0 : 1
        width: body.hitWidth
        height: body.hitHeight

        HoverHandler {
            id: hover
        }

        IslandBody {
            id: body

            anchors.horizontalCenter: parent.horizontalCenter
            // qmllint disable missing-property
            output: root.screen ? root.screen.name : ""
            // qmllint enable missing-property
        }
    }

    // A click elsewhere on this monitor closes a pinned state; the hole keeps the island clickable. The
    // surface starts at the monitor's top-left corner, so the hit area is at the same place in both.
    ClickCatcher {
        screen: root.screen
        holeX: IslandState.hitRect.x
        holeY: IslandState.hitRect.y
        holeWidth: IslandState.hitRect.width
        holeHeight: IslandState.hitRect.height
        menuHole: IslandState.menuRect
    }

    // For the click catcher's hole and the idle dim's
    Binding {
        target: IslandState
        property: "hitRect"
        value: Qt.rect(Math.floor(hitArea.x), hitArea.y, hitArea.width, hitArea.height)
    }

    // body.menuBox is in hit-area coordinates; hitRect places it on the monitor
    Binding {
        target: IslandState
        property: "menuRect"
        value: body.menuBox.width > 0 ? Qt.rect(IslandState.hitRect.x + body.menuBox.x, IslandState.hitRect.y + body.menuBox.y, body.menuBox.width, body.menuBox.height) : Qt.rect(0, 0, 0, 0)
    }

    // Hovering the notch opens the bar (island.hover.open); leaving closes it if hover opened it. A peek
    // under the pointer stays (so a click lands) and waits. Not while hidden: a peek over a fullscreen window
    // that ended under the pointer would open the bar.
    Timer {
        id: hoverOpen
        interval: Settings.values.island.hover.delay
        onTriggered: if (Settings.values.island.hover.open && hover.hovered && IslandState.mode === "rest" && !IslandState.hidden)
            IslandState.open("bar", true)
    }

    Timer {
        id: hoverClose
        interval: Settings.values.island.hover.leave
        onTriggered: if (!hover.hovered && IslandState.hoverOpened && !IslandState.menuShown)
            IslandState.close()
    }

    Timer {
        id: autoCloseTimer
        interval: Settings.values.island.closeDelay
        running: root.autoClose
        onTriggered: IslandState.close()
    }

    Connections {
        target: hover

        function onHoveredChanged(): void {
            IslandState.holdPeek(hover.hovered);
            if (hover.hovered) {
                hoverClose.stop();
                hoverOpen.restart();
            } else {
                hoverOpen.stop();
                hoverClose.restart();
            }
        }
    }

    Connections {
        target: IslandState

        // Another state opened while the timer runs: the new one gets the full delay
        function onModeChanged(): void {
            if (autoCloseTimer.running)
                autoCloseTimer.restart();
        }

        // A menu closed with the pointer elsewhere: the hover-opened bar closes as if just left
        function onMenuShownChanged(): void {
            if (!IslandState.menuShown && !hover.hovered)
                hoverClose.restart();
        }
    }
}

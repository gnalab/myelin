pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.lib
import qs.services
import qs.theme
import qs.widgets

// Side monitors: a small notch with that monitor's workspaces; reserves no space, takes no keyboard. A dot
// under the pointer grows (no caption: no bar), a click focuses its workspace, the wheel steps. Unmapped
// under a fullscreen window (island.fullscreen.hide). `output` is read in place of `screen`: setting
// `visible` creates the window, which emits screenChanged on the spot (a binding loop).
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    property string output: ""

    anchors.top: true
    implicitWidth: dots.implicitWidth + 2 * Theme.sidePadding
    implicitHeight: Theme.sideHeight
    color: "transparent"
    visible: dots.count > 0 && !IslandState.userHidden && !(Settings.values.island.fullscreen.hide && Compositor.fullscreenOn(root.output))

    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "myelin-side"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Only the notch takes the pointer
    mask: Region {
        item: strip
    }

    Rectangle {
        id: strip

        anchors.fill: parent
        color: Theme.sideBackground
        bottomLeftRadius: Theme.sideRadius
        bottomRightRadius: Theme.sideRadius

        WorkspaceDots {
            id: dots

            anchors.centerIn: parent
            output: root.output
            dotSize: Theme.sideDotSize
            spacing: Theme.sideDotSpacing
            activeColor: Theme.sideDotActive
            hoverScale: Theme.sideDotHoverScale
            hovered: hover.hovered ? dots.indexAt(hover.point.position.x - dots.x) : -1
        }

        HoverHandler {
            id: hover
        }

        // The nearest dot: the dots are smaller than a pointer's aim
        TapHandler {
            onTapped: eventPoint => {
                const i = dots.indexAt(eventPoint.position.x - dots.x);
                if (i >= 0)
                    Compositor.focusWorkspace(dots.workspaces[i].id);
            }
        }

        // Up: previous, down: next; the vertical wheel only
        WheelHandler {
            target: null
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const step = notches.step(event);
                if (step !== 0)
                    Compositor.stepWorkspace(root.output, step);
            }
        }

        WheelSteps {
            id: notches

            interval: Theme.workspaceScrollGap
        }
    }
}

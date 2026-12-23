pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.services
import qs.theme
import qs.widgets

// The bar output's workspace dots; a dot focuses its workspace, the caption names the dot nearest the pointer
BarPart {
    id: root

    required property string output

    // "Workspace 3": the compositor's number (Hyprland's default names), else its place among the output's
    // workspaces (counting hidden empty ones), then a name ("Workspace 2 · notes"); the detail is its
    // windows: "2 windows", "1 window", "empty"
    function workspaceName(ws: var, index: int): string {
        const name = ws.name ?? "";
        const title = "Workspace " + (/^\d+$/.test(name) ? name : (ws.place ?? index + 1));
        return /^\d+$/.test(name) || name === "" ? title : title + " · " + name;
    }
    function workspaceDetail(windows: int): string {
        return windows === 0 ? "empty" : windows === 1 ? "1 window" : windows + " windows";
    }

    shown: dots.count > 0
    implicitWidth: dots.implicitWidth
    implicitHeight: dots.implicitHeight

    WorkspaceDots {
        id: dots

        output: root.output
        interactive: true
        activeWidth: Theme.barDotActiveWidth

        HoverHandler {
            id: dotsHover

            margin: Theme.dotHitMargin
        }

        CaptionSource {
            readonly property int index: dotsHover.hovered ? dots.indexAt(dotsHover.point.position.x) : -1
            readonly property var workspace: index >= 0 ? dots.workspaces[index] ?? null : null

            hovered: workspace !== null
            name: workspace ? root.workspaceName(workspace, index) : ""
            detail: workspace ? root.workspaceDetail(Compositor.windowCount(workspace.id)) : ""
        }
    }
}

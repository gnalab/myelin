pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.settings

// Gallery fixture for services/Compositor.qml: the world's workspaces (on every output; `windows`, optional
// `name`), `layouts`, `layoutIndex` and fullscreen flag; actions do nothing
Singleton {
    id: root

    readonly property var data: Fixture.world.compositor ?? {}

    readonly property string backend: "gallery"
    readonly property var workspaces: data.workspaces ?? []
    readonly property string focusedOutput: data.focusedOutput ?? ""
    readonly property bool fullscreen: data.fullscreen ?? false

    property string restoreTarget: ""

    function fullscreenOn(output: string): bool {
        return fullscreen;
    }

    function workspacesOn(output: string): var {
        const all = Settings.values.workspaces.empty;
        return workspaces.filter(ws => all || (ws.active ?? false) || (ws.windows ?? 0) > 0).map(ws => ({
                    id: ws.id,
                    name: ws.name ?? "",
                    active: ws.active ?? false,
                    urgent: ws.urgent ?? false,
                    empty: (ws.windows ?? 0) === 0
                }));
    }

    readonly property var windowCounts: workspaces.reduce((acc, ws) => {
        if ((ws.windows ?? 0) > 0)
            acc[ws.id] = ws.windows;
        return acc;
    }, {})

    function windowCount(id: var): int {
        return windowCounts[id] ?? 0;
    }

    readonly property var layouts: data.layouts ?? []
    readonly property int layoutCount: layouts.length
    readonly property int layoutIndex: data.layoutIndex ?? 0
    readonly property string layoutName: layouts[layoutIndex] ?? ""
    readonly property string layoutShort: Xkb.shortName(layoutName)

    signal layoutSwitched

    function switchLayout(step: int): void {
    }

    function focusWorkspace(id: var): void {
    }

    function stepWorkspace(output: string, step: int): void {
    }

    function focusOutput(name: string): void {
    }

    function focusEmptyWorkspace(): void {
    }

    function restoreFocus(name: string): void {
    }

    function cancelRestore(): bool {
        return false;
    }

    function powerOffMonitors(): void {
    }

    function powerOnMonitors(): void {
    }

    function quit(): void {
    }
}

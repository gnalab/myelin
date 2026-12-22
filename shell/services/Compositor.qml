pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

// The one place that knows which compositor runs; the backends (Niri,
// HyprlandIpc) are used only here. Workspace: { id (what focusWorkspace
// takes), index (order on its output), name, output (ShellScreen.name),
// active, focused, urgent, empty }.
Singleton {
    id: root

    readonly property string backend: (Quickshell.env("NIRI_SOCKET") ?? "") !== "" ? "niri" : (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? "") !== "" ? "hyprland" : ""

    // Singletons are created on first access, so the conditional keeps the unused
    // backend (and its IPC connection) from starting at all
    readonly property var workspaces: backend === "niri" ? Niri.workspaces : backend === "hyprland" ? HyprlandIpc.workspaces : []

    readonly property string focusedOutput: backend === "niri" ? Niri.focusedOutput : backend === "hyprland" ? HyprlandIpc.focusedOutput : ""

    // niri: the window last focused there; Hyprland: the active workspace has one
    readonly property var fullscreenOutputs: backend === "niri" ? Niri.fullscreenOutputs : backend === "hyprland" ? HyprlandIpc.fullscreenOutputs : []

    function fullscreenOn(output: string): bool {
        return fullscreenOutputs.includes(output);
    }

    // Whether the output had a window focused before the island took the keyboard
    // (where a paste goes). niri: the remembered window is still there;
    // Hyprland: always true.
    function hasWindow(output: string): bool {
        return backend === "niri" ? Niri.hasWindow(output) : true;
    }

    // The workspaces the dots show, in order; each keeps `place`, its 1-based
    // position among all of the output's workspaces
    function workspacesOn(output: string): var {
        const all = Settings.values.workspaces.empty;
        return workspaces.filter(ws => ws.output === output).sort((a, b) => a.index - b.index).map((ws, i) => Object.assign({}, ws, {
                place: i + 1
            })).filter(ws => all || ws.active || !ws.empty);
    }

    // Workspace id -> window count; reassigned only when a count changes
    property var windowCounts: ({})
    readonly property var backendCounts: backend === "niri" ? Niri.windowCounts : backend === "hyprland" ? HyprlandIpc.windowCounts : ({})

    function windowCount(id: var): int {
        return windowCounts[id] ?? 0;
    }

    function sameCounts(a: var, b: var): bool {
        const keys = Object.keys(a);
        return keys.length === Object.keys(b).length && keys.every(k => a[k] === b[k]);
    }

    onBackendCountsChanged: {
        if (!sameCounts(backendCounts, windowCounts))
            windowCounts = backendCounts;
    }

    readonly property int layoutCount: backend === "niri" ? Niri.layoutNames.length : backend === "hyprland" ? HyprlandIpc.layoutCodes.length : 0
    readonly property int layoutIndex: backend === "niri" ? Niri.layoutIndex : backend === "hyprland" ? HyprlandIpc.layoutIndex : 0
    readonly property string layoutName: backend === "niri" ? (Niri.layoutNames[Niri.layoutIndex] ?? "") : backend === "hyprland" ? HyprlandIpc.layoutName : ""
    readonly property string layoutShort: backend === "niri" ? Xkb.shortName(layoutName) : backend === "hyprland" ? (HyprlandIpc.layoutCodes[HyprlandIpc.layoutIndex] ?? "").toUpperCase() : ""

    // Not when the layouts are read again or the compositor reconnects
    signal layoutSwitched

    function switchLayout(step: int): void {
        if (backend === "niri")
            Niri.switchLayout(step);
        else if (backend === "hyprland")
            HyprlandIpc.switchLayout(step);
    }

    Connections {
        target: root.backend === "niri" ? Niri : null

        function onLayoutSwitched(): void {
            root.layoutSwitched();
        }
    }

    Connections {
        target: root.backend === "hyprland" ? HyprlandIpc : null

        function onLayoutSwitched(): void {
            root.layoutSwitched();
        }
    }

    function focusWorkspace(id: var): void {
        if (backend === "niri")
            Niri.focusWorkspace(id);
        else if (backend === "hyprland")
            HyprlandIpc.focusWorkspace(id);
    }

    // The workspace before (-1) or after (1) the active one among the dots
    function stepWorkspace(output: string, step: int): void {
        const all = workspacesOn(output);
        const i = all.findIndex(ws => ws.active);
        const j = i + step;
        if (i >= 0 && j >= 0 && j < all.length)
            focusWorkspace(all[j].id);
    }

    // Focuses an empty workspace for the window about to open, on the output
    // the focus is going back to, else the focused one. Sent before the launch:
    // niri fixes a new window's output and workspace at its first configure.
    function focusEmptyWorkspace(): void {
        const output = restoreTarget !== "" ? restoreTarget : focusedOutput;
        if (backend === "niri") {
            const ws = emptyWorkspaceOn(output);
            if (ws)
                Niri.focusWorkspace(ws.id);
        } else if (backend === "hyprland") {
            HyprlandIpc.focusEmptyWorkspace(output);
        }
    }

    function emptyWorkspaceOn(output: string): var {
        return workspaces.filter(ws => ws.output === output && ws.name === "" && ws.empty).sort((a, b) => b.index - a.index)[0] ?? null;
    }

    function focusOutput(name: string): void {
        if (backend === "niri")
            Niri.focusOutput(name);
        else if (backend === "hyprland")
            HyprlandIpc.focusOutput(name);
    }

    // The output restoreFocus is moving the focus back to, until it has it; a
    // paste waits for it
    property string restoreTarget: ""

    // Sent at once, while the island still holds the keyboard: niri moves the
    // focus when the request arrives and the island lets go only at its next
    // commit, so its own output never gets the focus in between.
    function restoreFocus(name: string): void {
        restoreTarget = name;
        focusOutput(name);
        restoreTimeout.restart();
    }

    // Drops a restore under way; true when a move had been sent (the caller
    // takes the focus back)
    function cancelRestore(): bool {
        const sent = restoreTarget !== "";
        restoreTimeout.stop();
        restoreTarget = "";
        return sent;
    }

    onFocusedOutputChanged: {
        if (restoreTarget !== "" && focusedOutput === restoreTarget) {
            restoreTimeout.stop();
            restoreTarget = "";
        }
    }

    // The output went away or the request failed: a paste waits no longer
    Timer {
        id: restoreTimeout

        interval: 1000
        onTriggered: root.restoreTarget = ""
    }

    // niri also powers them on by itself at the next input
    function powerOffMonitors(): void {
        if (backend === "niri")
            Niri.powerOffMonitors();
        else if (backend === "hyprland")
            HyprlandIpc.powerOffMonitors();
    }

    function powerOnMonitors(): void {
        if (backend === "niri")
            Niri.powerOnMonitors();
        else if (backend === "hyprland")
            HyprlandIpc.powerOnMonitors();
    }

    function quit(): void {
        if (backend === "niri")
            Niri.quit();
        else if (backend === "hyprland")
            HyprlandIpc.quit();
    }

    Component.onCompleted: {
        windowCounts = backendCounts;
        if (backend === "")
            console.warn("compositor: neither niri nor Hyprland found, no workspaces");
    }
}

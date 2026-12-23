pragma Singleton

import QtQuick
import Quickshell

// Copied over services/Niri.qml or HyprlandIpc.qml: compositor state set by the test; focus requests
// recorded in `calls` ([name, argument] each), other requests do nothing
Singleton {
    property var workspaces: []
    property string focusedOutput: ""
    property var fullscreenOutputs: []
    property var windowCounts: ({})
    property var layoutNames: []
    property int layoutIndex: 0
    property var layoutCodes: []
    property string layoutName: ""
    property var calls: []
    signal layoutSwitched
    function switchLayout(step: int): void {
    }
    function focusWorkspace(id: var): void {
        calls = calls.concat([["focusWorkspace", id]]);
    }
    function focusOutput(name: string): void {
        calls = calls.concat([["focusOutput", name]]);
    }
    function focusEmptyWorkspace(output: string): void {
        calls = calls.concat([["focusEmptyWorkspace", output]]);
    }
    function powerOffMonitors(): void {
    }
    function powerOnMonitors(): void {
    }
    function quit(): void {
    }
}

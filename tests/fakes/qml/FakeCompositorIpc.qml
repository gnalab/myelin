pragma Singleton

import QtQuick
import Quickshell

// services/Niri.qml or services/HyprlandIpc.qml in a copy (copied over
// either): the compositor's state, set by the test, and the requests the
// shell makes to focus, recorded in `calls` ([name, argument] each; the
// other requests do nothing)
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

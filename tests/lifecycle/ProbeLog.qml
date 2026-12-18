// Test-only core singleton (laid into services/ of the test copy): counts
// the probe runtime's life events; reload popup inhibited (offscreen it fails
// and IPC answers "Not ready" after a hot reload)
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property int created: 0
    property int alive: 0
    property int windows: 0
    property int pings: 0
    property int modes: 0
    property int noen: 0

    signal fired

    IpcHandler {
        target: "probelog"

        function state(): string {
            return `created=${root.created} alive=${root.alive} windows=${root.windows} pings=${root.pings} modes=${root.modes} noen=${root.noen}`;
        }
        function fire(): void {
            root.fired();
        }
        // enable off and on again in one call (no event loop turn between)
        function flip(): void {
            Settings.load('{ "probe": { "enable": false } }');
            Settings.load('{ "probe": { "enable": true } }');
        }
    }

    Connections {
        target: Quickshell

        function onReloadCompleted(): void {
            Quickshell.inhibitReloadPopup();
        }
    }
}

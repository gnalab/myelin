pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Hyprland backend of Compositor (Quickshell.Hyprland, plus the request
// socket for layouts). Untested on a live session, only linted. Workspaces
// are keyed by name: since Hyprland 0.57 every named workspace's id is -1.
Singleton {
    id: root

    // Special workspaces are left out; the values are sorted by id
    readonly property var workspaces: Hyprland.workspaces.values.filter(ws => !ws.name.startsWith("special:")).map((ws, i) => ({
                id: ws.name,
                index: i,
                name: ws.name,
                output: ws.monitor ? ws.monitor.name : "",
                active: ws.active,
                focused: ws.focused,
                urgent: ws.urgent,
                empty: (windowCounts[ws.name] ?? 0) === 0
            }))

    readonly property var windowCounts: {
        const counts = {};
        for (const ws of Hyprland.workspaces.values) {
            const n = ws.toplevels.values.length;
            if (n > 0)
                counts[ws.name] = n;
        }
        return counts;
    }

    // The main keyboard's layouts (`j/devices`): codes ("us"), index, name
    property string keyboard: ""
    property var layoutCodes: []
    property int layoutIndex: 0
    property string layoutName: ""
    signal layoutSwitched

    // HyprlandMonitor.name is the connector name, as ShellScreen.name
    readonly property string focusedOutput: Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""

    readonly property var fullscreenOutputs: Hyprland.monitors.values.filter(m => m.activeWorkspace?.hasFullscreen ?? false).map(m => m.name)

    function focusWorkspace(id: var): void {
        const target = Hyprland.workspaces.values.find(ws => ws.name === id);
        if (target)
            target.activate();
    }

    // The Lua form follows Quickshell's HyprlandWorkspace::activate; unchecked
    function focusOutput(name: string): void {
        if (Hyprland.usingLua)
            Hyprland.dispatch(`hl.dsp.focus({ monitor = "${name.replace(/["\\]/g, "\\$&")}" })`);
        else
            Hyprland.dispatch("focusmonitor " + name);
    }

    // Untested; the Lua form is a guess, unchecked against Hyprland's Lua API
    function focusEmptyWorkspace(output: string): void {
        if (output !== "")
            focusOutput(output);
        Hyprland.dispatch(Hyprland.usingLua ? 'hl.dsp.focus({ workspace = "emptym" })' : "workspace emptym");
    }

    // The Lua forms below are guesses, unchecked against Hyprland's Lua API
    function powerOffMonitors(): void {
        Hyprland.dispatch(Hyprland.usingLua ? 'hl.dsp.dpms({ action = "off" })' : "dpms off");
    }

    function powerOnMonitors(): void {
        Hyprland.dispatch(Hyprland.usingLua ? 'hl.dsp.dpms({ action = "on" })' : "dpms on");
    }

    function quit(): void {
        Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.exit()" : "exit");
    }

    // switchxkblayout is a request, not a dispatcher (the same with Lua)
    function switchLayout(step: int): void {
        if (keyboard !== "")
            request(`switchxkblayout ${keyboard} ${step > 0 ? "next" : "prev"}`, false);
    }

    // `switched`: after an activelayout event, so a new index is a switch
    function readLayouts(switched: bool): void {
        request("j/devices", switched);
    }

    // Hyprland writes `"active_layout_index": none` (not JSON) without an index
    function readDevices(text: string, switched: bool): void {
        let devices;
        try {
            devices = JSON.parse(text.replace(/"active_layout_index": none/g, '"active_layout_index": null'));
        } catch (e) {
            console.warn("hyprland: bad devices reply:", text.substring(0, 200));
            return;
        }
        const kb = (devices.keyboards ?? []).find(k => k.main) ?? null;
        if (!kb)
            return;
        const index = kb.active_layout_index ?? 0;
        const changed = index !== layoutIndex;
        keyboard = kb.name;
        layoutCodes = kb.layout === "" ? [] : kb.layout.split(",");
        layoutName = kb.active_keymap ?? "";
        layoutIndex = index;
        if (switched && changed)
            layoutSwitched();
    }

    // One request per connection (Hyprland answers and closes), in order
    function request(text: string, switched: bool): void {
        const idle = requests.queue.length === 0;
        requests.queue = requests.queue.concat([
            {
                text,
                switched
            }
        ]);
        if (idle)
            requests.connected = true;
    }

    function answered(req: var, reply: string): void {
        if (req.text === "j/devices")
            readDevices(reply, req.switched);
        else if (reply.trim() !== "ok")
            console.warn("hyprland:", req.text, "failed:", reply.trim());
    }

    Socket {
        id: requests

        property var queue: []
        property string reply: ""

        path: Hyprland.requestSocketPath
        onConnectedChanged: {
            if (connected) {
                reply = "";
                write(queue[0].text);
                flush();
            } else if (queue.length > 0) {
                const req = queue[0];
                queue = queue.slice(1);
                root.answered(req, reply);
                if (queue.length > 0)
                    connected = true;
            }
        }
        // Hyprland closes after each answer, which Quickshell logs as a harmless
        // PeerClosedError; only an error with requests waiting is a failure
        onError: {
            if (!connected && queue.length > 0) {
                console.warn("hyprland: request socket failed, dropped:", queue.map(q => q.text).join("; "));
                queue = [];
            }
        }

        // The reply is complete when Hyprland closes the connection
        parser: SplitParser {
            splitMarker: ""
            onRead: data => requests.reply += data
        }
    }

    // Only the main keyboard's layout is the bar's; the event's layout name
    // may hold commas, so it is split into two fields only
    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent): void {
            if (event.name === "activelayout") {
                const args = event.parse(2);
                if (args[0] === root.keyboard)
                    root.readLayouts(true);
            } else if (event.name === "configreloaded") {
                root.readLayouts(false);
            }
        }
    }

    Component.onCompleted: readLayouts(false)
}

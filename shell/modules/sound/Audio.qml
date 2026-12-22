pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire

import qs.lib
import qs.services

import "Sinks.js" as Sinks

// PipeWire audio: default output volume, the outputs, apps playing (and moving them to another
// output), apps recording with the default input's volume, and default-output switches. A
// Bluetooth output's battery comes from BlueZ, an app's icon from its stream or desktop entry.
Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    // A node's audio properties stay empty until it is tracked (bound)
    readonly property bool ready: sink !== null && sink.ready && sink.audio !== null
    // 0..1, above 1 when boosted (up to `max`, or further by another mixer); 0 without a sink
    readonly property real volume: ready ? sink.audio.volume : 0
    // Highest volume set here
    readonly property real max: Sinks.highest(Settings.values.sound.max)
    // Slider and volume key step
    readonly property real step: Sinks.step(Settings.values.sound.step)
    readonly property bool muted: ready ? sink.audio.muted : false

    // qmllint disable missing-property
    readonly property var nodes: Pipewire.nodes.values
    // qmllint enable missing-property
    // Outputs (Audio/Sink or Audio/Duplex). Names need no binding, properties (Sinks.kind) do;
    // see viewing.
    readonly property var sinks: nodes.filter(n => n.isSink && !n.isStream && n.audio !== null)
    // Apps playing (Stream/Output/Audio); volume and properties are real only once bound
    readonly property var streams: nodes.filter(n => n.isSink && n.isStream && n.audio !== null)
    readonly property var readyStreams: streams.filter(n => n.ready)
    // qmllint disable missing-property
    readonly property var links: Pipewire.linkGroups.values
    // qmllint enable missing-property
    // One entry per appName() (a browser's tabs are one row); the app functions below take it
    readonly property var apps: [...new Set(readyStreams.map(n => appName(n)))]
    // Set while a view shows outputs and streams; only then are they bound
    property bool viewing: false

    // Default input; volume and mute are real while bound (`viewing` and micShown)
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool micReady: source !== null && source.ready && source.audio !== null
    readonly property real micVolume: micReady ? source.audio.volume : 0
    readonly property bool micMuted: micReady ? source.audio.muted : false
    // Links from a microphone (Audio/Source) into a capture stream (Stream/Input/Audio), always
    // bound (a link's state is real only then). Monitor readers like cava read a sink: not included.
    readonly property var micLinks: links.filter(l => l.source && l.target && isMic(l.source) && l.target.isStream)
    // Their streams carrying sound (Active: not paused, not an idle filter), always bound
    readonly property var capturing: [...new Set(micLinks.filter(l => l.state === PwLinkState.Active).map(l => l.target))]
    // Capturing streams except level meters
    readonly property var recorders: capturing.filter(n => !isMeter(n))
    readonly property var recordingApps: [...new Set(recorders.filter(n => n.ready).map(n => appName(n)))]
    readonly property bool micShown: Sinks.micShown(Settings.values.sound.mic, recorders.length > 0)

    // "Play on" works: pw-metadata present and more than one output
    readonly property bool canMove: Tools.available("pw-metadata") && sinks.length > 1
    // Read so appIcon() runs again once the first desktop entry scan finishes
    // qmllint disable missing-property
    readonly property var entries: DesktopEntries.applications.values
    // qmllint enable missing-property

    // Volume or mute of the same sink changed (keys, another mixer, the slider). Not sent for a
    // sink's first value: at startup, after a default-sink switch or a PipeWire restart.
    signal adjusted(volume: real, muted: bool)

    // { sink, volume, muted } last seen while ready; null while not, so the next first value
    // emits nothing
    property var last: null

    // The default output changed to another device, after `settleTime` ms. Not sent at startup,
    // after a PipeWire restart (Quickshell drops every node), when the previous output went away
    // (headset off; a Bluetooth profile switch makes a new node and may pass another sink, which
    // the settle time hides), or for setDefaultSink().
    signal switched(name: string, headphones: bool)

    // Default output after settling, or null
    property var settled: null
    // Output setDefaultSink() asked for, until the next settle
    property var picked: null
    readonly property int settleTime: 500

    // Reads the sink itself: on a switch the properties above may still hold the old sink's values
    function track(): void {
        const audio = sink !== null && sink.ready ? sink.audio : null;
        if (audio === null) {
            last = null;
            return;
        }
        const previous = last;
        last = {
            sink: sink,
            volume: audio.volume,
            muted: audio.muted
        };
        if (previous && previous.sink === last.sink && (previous.volume !== last.volume || previous.muted !== last.muted))
            adjusted(last.volume, last.muted);
    }

    onReadyChanged: {
        track();
        settleTimer.restart();
    }
    onSinkChanged: {
        track();
        settleTimer.restart();
    }
    onVolumeChanged: track()
    onMutedChanged: track()

    // See switched; an unbound sink waits for onReadyChanged
    function settle(): void {
        if (sink !== null && !ready)
            return;
        const before = settled;
        settled = sink;
        if (sink === null)
            return;
        const mine = sink === picked;
        picked = null;
        if (before !== null && before !== sink && nodes.includes(before) && !mine)
            switched(Sinks.name(sink), Sinks.kind(sink) === "headphones");
    }

    Timer {
        id: settleTimer

        interval: root.settleTime
        onTriggered: root.settle()
    }

    // Clamped to 0..max; false without an output or when unchanged
    function setVolume(value: real): bool {
        const v = Math.max(0, Math.min(max, value));
        if (!ready || Math.abs(v - volume) < 0.0005)
            return false;
        sink.audio.volume = v;
        return true;
    }

    // `steps` times `step`, as the sliders move (Steps.by); false when unchanged
    function stepVolume(steps: int): bool {
        const v = Steps.by(volume, steps, step, max);
        return v >= 0 && setVolume(v);
    }

    function setMuted(value: bool): void {
        if (ready)
            sink.audio.muted = value;
    }

    function toggleMute(): void {
        setMuted(!muted);
    }

    // An Audio/Source node: not an output, not a stream
    function isMic(node: var): bool {
        return !node.isSink && !node.isStream && node.audio !== null;
    }

    // A level meter stream (stream.monitor, or media.category Monitor or Manager); known once bound
    function isMeter(node: var): bool {
        const p = node.properties ?? {};
        return String(p["stream.monitor"]) === "true" || ["Monitor", "Manager"].includes(p["media.category"]);
    }

    // Clamped to 0..1
    function setMicVolume(value: real): void {
        if (micReady)
            source.audio.volume = Math.max(0, Math.min(1, value));
    }

    function setMicMuted(value: bool): void {
        if (micReady)
            source.audio.muted = value;
    }

    // Battery 0..1 of the BlueZ device with the sink's address; -1 for non-Bluetooth outputs or
    // when unreported
    function sinkBattery(node: var): real {
        const address = (node?.properties?.["api.bluez5.address"] ?? "").toUpperCase();
        if (address === "")
            return -1;
        // qmllint disable missing-property
        const device = Bluetooth.devices.values.find(d => d.address.toUpperCase() === address);
        // qmllint enable missing-property
        return device && device.batteryAvailable ? device.battery : -1;
    }

    // Like `wpctl set-default`: WirePlumber moves the streams and remembers the choice. `sink`
    // follows once it switched; neither `adjusted` nor `switched` is sent.
    function setDefaultSink(node: var): void {
        if (node && sinks.includes(node)) {
            picked = node;
            Pipewire.preferredDefaultAudioSink = node;
        }
    }

    // application.name, else the node's description or name
    function appName(node: var): string {
        const props = node.ready ? node.properties : {};
        return props["application.name"] || node.description || node.name;
    }

    function appStreams(app: string): var {
        return readyStreams.filter(n => appName(n) === app);
    }

    // Image source of the icon its stream names, else of its desktop entry (by app id, program or
    // name), or ""
    function appIcon(app: string): string {
        for (const n of appStreams(app)) {
            const p = n.properties;
            const named = p["application.icon-name"] || p["application.icon_name"];
            const source = named ? iconSource(named) : "";
            if (source !== "")
                return source;
        }
        if (entries.length === 0)
            return "";
        for (const n of appStreams(app)) {
            const p = n.properties;
            for (const id of [p["application.id"], p["pipewire.access.portal.app_id"], p["application.process.binary"], app]) {
                const entry = id ? DesktopEntries.heuristicLookup(id) : null;
                if (entry && entry.icon)
                    return iconSource(entry.icon);
            }
        }
        return "";
    }

    // Themed icon name or file path -> image source, "" when the theme lacks it
    function iconSource(icon: string): string {
        return icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, true);
    }

    // Loudest of its streams
    function appVolume(app: string): real {
        return appStreams(app).reduce((v, n) => Math.max(v, n.audio.volume), 0);
    }

    // Muted when every stream of the app is
    function appMuted(app: string): bool {
        const streams = appStreams(app);
        return streams.length > 0 && streams.every(n => n.audio.muted);
    }

    // Every stream to the same level, clamped to 0..max
    function setAppVolume(app: string, value: real): void {
        const v = Math.max(0, Math.min(max, value));
        for (const n of appStreams(app))
            n.audio.volume = v;
    }

    function setAppMuted(app: string, value: bool): void {
        for (const n of appStreams(app))
            n.audio.muted = value;
    }

    // Output its first linked stream links to, or null
    function appOutput(app: string): var {
        for (const n of appStreams(app)) {
            const link = links.find(l => l.source === n && sinks.includes(l.target));
            if (link)
                return link.target;
        }
        return null;
    }

    // `pw-metadata <stream id> target.object <object.serial>`: WirePlumber moves the streams and
    // remembers the target only for a serial (node.name, the fallback while unbound, moves without
    // remembering). For the default output the key is deleted so they follow the default again.
    // node.dont-move streams stay; a vanished target falls back to the default.
    function playOn(app: string, node: var): void {
        if (!canMove || !sinks.includes(node))
            return;
        const serial = node.properties?.["object.serial"];
        const target = serial !== undefined && serial !== "" ? String(serial) : node.name;
        for (const n of appStreams(app))
            Quickshell.execDetached(node === sink ? ["pw-metadata", "-d", String(n.id), "target.object"] : ["pw-metadata", String(n.id), "target.object", target]);
    }

    // Always bound; the second tracker binds outputs, streams and the shown mic while `viewing`
    PwObjectTracker {
        objects: (root.sink ? [root.sink] : []).concat(root.micLinks, root.capturing)
    }

    PwObjectTracker {
        objects: root.viewing ? root.sinks.concat(root.streams, root.micShown ? [root.source] : []) : []
    }
}

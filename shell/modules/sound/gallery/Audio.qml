pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.lib
import qs.services

import "Sinks.js" as Sinks

// Gallery fixture for Audio.qml: the world's outputs, streams and mic as plain objects. Setters
// only record into `calls`. Gives Bus the mic itself while the module is on (no Main.qml here).
//
// world.audio: { volume, muted, ready, sink (index), sinks: [{ name, description, properties,
// battery }], streams: [{ app, icon (path), volume, muted, sink (index) }], mic: { volume, muted,
// apps }, canMove (default true) }
Singleton {
    id: root

    readonly property var data: Fixture.world.audio ?? {}

    readonly property var sinks: (data.sinks ?? []).map(s => ({
                name: s.name ?? "",
                description: s.description ?? "",
                nickname: "",
                properties: s.properties ?? {},
                battery: s.battery ?? -1
            }))
    readonly property var sink: sinks[data.sink ?? 0] ?? null
    readonly property bool ready: (data.ready ?? true) && sink !== null
    readonly property real volume: ready ? data.volume ?? 0 : 0
    readonly property bool muted: ready ? data.muted ?? false : false
    readonly property real max: Sinks.highest(Settings.values.sound.max)
    readonly property real step: Sinks.step(Settings.values.sound.step)

    readonly property var streams: (data.streams ?? []).map(s => ({
                app: s.app,
                icon: s.icon ?? "",
                volume: s.volume ?? 1,
                muted: s.muted ?? false,
                sink: s.sink ?? data.sink ?? 0
            }))
    readonly property var readyStreams: streams
    readonly property var apps: [...new Set(readyStreams.map(n => n.app))]

    property bool viewing: false

    readonly property var mic: data.mic ?? null
    readonly property bool micReady: mic !== null
    readonly property real micVolume: mic?.volume ?? 0
    readonly property bool micMuted: mic?.muted ?? false
    readonly property var recordingApps: mic?.apps ?? []
    readonly property bool micShown: Sinks.micShown(Settings.values.sound.mic, recordingApps.length > 0)
    readonly property bool canMove: data.canMove ?? true

    // Setter calls, oldest first: { fn, args }
    property var calls: []

    signal adjusted(volume: real, muted: bool)
    signal switched(name: string, headphones: bool)

    function called(fn: string, args: var): void {
        calls = Fixture.called(calls, fn, args);
    }

    function setVolume(value: real): bool {
        called("setVolume", [value]);
        return false;
    }

    function stepVolume(steps: int): bool {
        called("stepVolume", [steps]);
        return false;
    }

    function setMuted(value: bool): void {
        called("setMuted", [value]);
    }

    function toggleMute(): void {
        called("toggleMute", []);
    }

    function setMicVolume(value: real): void {
        called("setMicVolume", [value]);
    }

    function setMicMuted(value: bool): void {
        called("setMicMuted", [value]);
    }

    function sinkBattery(node: var): real {
        return node?.battery ?? -1;
    }

    function setDefaultSink(node: var): void {
        called("setDefaultSink", [node]);
    }

    function appStreams(app: string): var {
        return readyStreams.filter(n => n.app === app);
    }

    function appIcon(app: string): string {
        const s = appStreams(app).find(n => n.icon !== "");
        return s ? Paths.url(s.icon) : "";
    }

    // Same rules as the real ones
    function appVolume(app: string): real {
        return appStreams(app).reduce((v, n) => Math.max(v, n.volume), 0);
    }

    function appMuted(app: string): bool {
        const streams = appStreams(app);
        return streams.length > 0 && streams.every(n => n.muted);
    }

    function setAppVolume(app: string, value: real): void {
        called("setAppVolume", [app, value]);
    }

    function setAppMuted(app: string, value: bool): void {
        called("setAppMuted", [app, value]);
    }

    function appOutput(app: string): var {
        const s = appStreams(app)[0];
        return s ? sinks[s.sink] ?? null : null;
    }

    function playOn(app: string, node: var): void {
        called("playOn", [app, node]);
    }

    LazyLoader {
        active: Settings.moduleOn("sound")

        MicProvider {}
    }
}

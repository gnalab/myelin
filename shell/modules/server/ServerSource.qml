pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

// One server.sources entry, read every `interval` s while the panel shows, else every
// server.background s (0: never). `result` = { name, kind, state, note, uptime, cpu, mem, disk,
// load (-1: unknown), services, stale }; a failed read keeps the last good numbers, marked `stale`.
// Only the kind's reader is created; nothing runs while `live` is false, and turning it false drops
// requests under way.
Scope {
    id: root

    // From ServerModel.normalize
    required property var src
    property bool live: false
    property bool viewing: false
    property int background: 0

    // ServerLocal, ServerCommand or ServerRemote
    readonly property var reader: local.item ?? command.item ?? remote.item
    property real lastGood: 0
    property var result: ({
            name: src.name,
            kind: src.kind,
            state: "loading",
            note: "",
            uptime: -1,
            cpu: -1,
            mem: -1,
            disk: -1,
            load: -1,
            services: (src.units ?? []).map(u => ({
                        name: u,
                        state: "unknown"
                    })),
            stale: false
        })

    function poll(): void {
        if (reader)
            reader.poll();
    }

    // A good read replaces everything, a failure only the state and note
    function take(r: var): void {
        const good = r.state === "ok" || r.state === "down";
        if (good)
            lastGood = Date.now();
        const base = good ? {
            uptime: -1,
            cpu: -1,
            mem: -1,
            disk: -1,
            load: -1,
            services: []
        } : result;
        result = Object.assign({}, base, r, {
            name: r.name || result.name,
            kind: src.kind,
            note: r.note ?? "",
            services: good ? r.services ?? [] : result.services,
            stale: !good && lastGood > 0
        });
    }

    LazyLoader {
        id: local

        active: root.src.kind === "local"

        ServerLocal {
            src: root.src
            onRead: r => root.take(r)
        }
    }

    onLiveChanged: if (!live && reader && typeof reader.abortAll === "function")
        reader.abortAll()
    // The reader may be created after the timer's first tick: read now
    onReaderChanged: if (reader && ticker.running)
        poll()

    LazyLoader {
        id: remote

        active: ["prometheus", "node", "glances", "kuma"].includes(root.src.kind)

        ServerRemote {
            src: root.src
            onRead: r => root.take(r)
        }
    }

    LazyLoader {
        id: command

        active: root.src.kind === "command"

        ServerCommand {
            src: root.src
            onRead: r => root.take(r)
        }
    }

    Timer {
        id: ticker

        interval: 1000 * (root.viewing ? root.src.interval : Math.max(root.background, root.src.interval))
        repeat: true
        triggeredOnStart: true
        running: root.live && (root.viewing || root.background > 0)
        onTriggered: root.poll()
    }
}

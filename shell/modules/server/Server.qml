pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.lib
import qs.services

import "ServerModel.js" as ServerModel

// Server panel state: a ServerSource per server.sources entry (recreated only when that key
// changes), merged into `servers` by ServerModel.merge. Nothing runs while the module is off.
Singleton {
    id: root

    readonly property bool live: Settings.moduleOn("server")
    // Bound by ServerView
    property bool viewing: false
    readonly property int background: Settings.values.server.background
    readonly property var metrics: Settings.values.server.metrics
    readonly property string sourcesKey: JSON.stringify(Settings.values.server.sources)
    readonly property var sources: ServerModel.normalize(JSON.parse(sourcesKey))

    // Created sources (a binding over objectAt() misses later ones)
    property var made: []
    readonly property var servers: ServerModel.merge(made.slice().sort((a, b) => a.src.id - b.src.id).map(s => s.result))
    readonly property bool anyDown: ServerModel.anyDown(servers)

    function summary(s: var): string {
        return ServerModel.summary(s, metrics, Format.uptimeText);
    }

    function refresh(): void {
        for (const s of made)
            s.poll();
    }

    onViewingChanged: if (viewing)
        refresh()

    Instantiator {
        model: root.sources

        delegate: ServerSource {
            required property var modelData

            src: modelData
            live: root.live
            viewing: root.viewing
            background: root.background
        }

        onObjectAdded: (index, object) => root.made = root.made.concat([object])
        onObjectRemoved: (index, object) => root.made = root.made.filter(o => o !== object)
    }
}

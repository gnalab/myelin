pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.lib
import qs.settings

import "../../lib/Json.js" as Json

// Launch frecency (halving every launcher.frecency days) in $XDG_STATE_HOME/myelin/launcher-usage.json
// ({ version: 2, apps: { <id>: { score, at, lastUsed, name } } }; version 1 read too), and the Recent
// commands in launcher-history.json (a leading space keeps one out). Both: folder 0700, file 600
// before the first read; never written before it, never overwriting an invalid file.
Scope {
    id: root

    // Desktop ids the system has now; missing apps last launched over 90 days ago are dropped on save.
    // Empty (not scanned yet): nothing is dropped.
    property var knownIds: []

    // { <id>: { score, at, lastUsed, name } }
    property var apps: ({})
    readonly property bool ready: usageFile.ready
    // Launches before the file was read, in the same form
    property var pending: ({})

    readonly property string path: Paths.state + "/launcher-usage.json"
    readonly property real keepMs: 90 * 24 * 3600 * 1000

    // Newest first (the Recent list)
    property var commands: []
    readonly property bool commandsReady: historyFile.ready
    // Run before the history file was read, newest first
    property var pendingCommands: []
    readonly property string historyPath: Paths.state + "/launcher-history.json"
    readonly property int historyMax: Settings.values.launcher.history

    // Score halved every launcher.frecency days since `at`; 0 for an app never launched
    function value(app: var, now: real): real {
        if (!app)
            return 0;
        const halfLife = Settings.values.launcher.frecency * 24 * 3600 * 1000;
        return app.score * Math.pow(2, -Math.max(0, now - app.at) / halfLife);
    }

    function bump(id: string, name: string): void {
        if (id === "")
            return;
        const launch = {
            score: 1,
            at: Date.now(),
            lastUsed: Date.now(),
            name: name
        };
        if (!ready) {
            pending = add(pending, id, launch);
            return;
        }
        apps = add(apps, id, launch);
        usageFile.save();
    }

    // A copy of `table` with newer usage `more` (a launch, or launches before the file was read) added
    // to `id`: the old score taken to more's time and summed. `more` sets the time even where the old
    // one lies ahead (clock set back), so new launches still count fully.
    function add(table: var, id: string, more: var): var {
        const out = Object.assign({}, table);
        const old = out[id];
        if (!old) {
            out[id] = more;
            return out;
        }
        out[id] = {
            score: value(old, more.at) + more.score,
            at: more.at,
            lastUsed: more.lastUsed,
            name: more.name || old.name
        };
        return out;
    }

    // Apps gone and not launched for 90 days are dropped (from `apps` too)
    function serialize(): string {
        const keep = {};
        const cutoff = Date.now() - keepMs;
        for (const id of Object.keys(apps)) {
            if (knownIds.length === 0 || knownIds.includes(id) || apps[id].lastUsed >= cutoff)
                keep[id] = apps[id];
        }
        apps = keep;
        return JSON.stringify({
            version: 2,
            apps: keep
        });
    }

    // {} for an empty file, null when unreadable. Version 1 counts become scores at their last launch.
    // Times ahead of now are taken as now, so they neither hold off the prune nor outweigh new launches.
    function parse(text: string): var {
        if (text.trim() === "")
            return {};
        const data = Json.parse(text);
        if (data === null || typeof data !== "object" || (data.version !== 1 && data.version !== 2) || data.apps === null || typeof data.apps !== "object" || Array.isArray(data.apps))
            return null;
        const out = {};
        const now = Date.now();
        for (const id of Object.keys(data.apps)) {
            const a = data.apps[id];
            if (a === null || typeof a !== "object")
                continue;
            const lastUsed = Math.min(now, Number.isFinite(a.lastUsed) ? a.lastUsed : 0);
            const score = data.version === 1 ? a.count : a.score;
            if (Number.isFinite(score) && score > 0)
                out[id] = {
                    score: score,
                    at: data.version === 1 ? lastUsed : Number.isFinite(a.at) ? Math.min(now, a.at) : lastUsed,
                    lastUsed: lastUsed,
                    name: typeof a.name === "string" ? a.name : ""
                };
        }
        return out;
    }

    function loaded(data: var): void {
        if (data === null) {
            console.warn("launcher:", path, "is not a usage file; counting in memory only, the file stays as it is");
            data = {};
        }
        let merged = data;
        for (const id of Object.keys(pending))
            merged = add(merged, id, pending[id]);
        apps = merged;
        const waiting = Object.keys(pending).length > 0;
        pending = {};
        if (waiting)
            usageFile.save();
    }

    // The command as typed goes first in Recent, an earlier copy dropped; not with a leading space.
    // launcher.history 0: the list stays empty (the file gets [] once; FileView skips equal text).
    function remember(text: string): void {
        const cmd = text.trim();
        if (cmd === "" || text.startsWith(" "))
            return;
        if (!commandsReady) {
            pendingCommands = withFirst(pendingCommands, cmd);
            return;
        }
        commands = withFirst(commands, cmd).slice(0, historyMax);
        historyFile.save();
    }

    function withFirst(list: var, cmd: string): var {
        return [cmd].concat(list.filter(c => c !== cmd));
    }

    // [] for an empty file, null when unreadable
    function parseHistory(text: string): var {
        if (text.trim() === "")
            return [];
        const data = Json.parse(text);
        if (data === null || typeof data !== "object" || data.version !== 1 || !Array.isArray(data.commands))
            return null;
        return data.commands.filter(c => typeof c === "string" && c.trim() !== "");
    }

    function historyLoaded(list: var): void {
        if (list === null) {
            console.warn("launcher:", historyPath, "is not a command history; Recent is kept in memory only, the file stays as it is");
            list = [];
        }
        let merged = list.filter((c, i) => list.indexOf(c) === i);
        for (const cmd of pendingCommands.slice().reverse())
            merged = withFirst(merged, cmd);
        const kept = merged.slice(0, historyMax);
        const changed = kept.length !== list.length || kept.some((c, i) => c !== list[i]);
        commands = kept;
        pendingCommands = [];
        if (changed)
            historyFile.save();
    }

    function serializeHistory(): string {
        return JSON.stringify({
            version: 1,
            commands: commands
        });
    }

    // Lowered: the list and the file shortened now; with the module off nothing is written
    onHistoryMaxChanged: {
        if (commandsReady && commands.length > historyMax && Settings.moduleOn("launcher")) {
            commands = commands.slice(0, historyMax);
            historyFile.save();
        }
    }

    // Folder 0700 and empty files 600 where missing, before either file is read
    Component.onCompleted: Paths.prepare(Paths.state, [root.path, root.historyPath], code => {
        if (code !== 0)
            console.warn("launcher: could not create", root.path, "or", root.historyPath);
        usageFile.path = root.path;
        historyFile.path = root.historyPath;
    })

    StateFile {
        id: usageFile

        parse: text => root.parse(text)
        serialize: () => root.serialize()
        loaded: value => root.loaded(value)
    }

    StateFile {
        id: historyFile

        parse: text => root.parseHistory(text)
        serialize: () => root.serializeHistory()
        loaded: value => root.historyLoaded(value)
    }
}

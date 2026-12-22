pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.lib
import qs.services

import "../../lib/Hide.js" as Hide
import "../../services/Match.js" as Match

// The launcher's apps: desktop entries but those launcher.hide names, ordered by
// match (Match.js) and frecency (AppUsage), started through Launch. Items are
// made once per scan, so a list keeps its rows while the query changes.
Singleton {
    id: root

    // qmllint disable missing-property
    readonly property var applications: DesktopEntries.applications.values
    // qmllint enable missing-property

    property var entries: []
    readonly property var hide: Settings.values.launcher.hide

    readonly property var commands: usage.commands

    function rebuild(): void {
        const items = [];
        for (const e of applications) {
            if (!e || Hide.named(hide, [e.id]))
                continue;
            items.push({
                entry: e,
                id: e.id,
                name: e.name || e.id,
                generic: e.genericName,
                icon: e.icon,
                actions: Array.from(e.actions),
                keys: Match.keys(e.name || e.id, e.genericName, Array.from(e.keywords), e.id, e.comment, Array.from(e.categories), e.command)
            });
        }
        entries = items;
    }

    onApplicationsChanged: Qt.callLater(rebuild)
    onHideChanged: Qt.callLater(rebuild)
    Component.onCompleted: rebuild()

    // A rescan may change entries in place without changing the list
    Connections {
        target: DesktopEntries

        function onApplicationsChanged(): void {
            Qt.callLater(root.rebuild);
        }
    }

    AppUsage {
        id: usage

        knownIds: root.entries.map(i => i.id)
    }

    // At most 50, by Match.tier, then frecency, then how much of the name is typed,
    // then name; an empty query lists all by frecency
    function search(query: string): var {
        // Read here so a binding on search() follows new launches
        const launched = usage.apps;
        const now = Date.now();
        const q = Match.fold(query.trim());
        const scored = [];
        for (const item of entries) {
            const tier = q === "" ? 0 : Match.tier(item.keys, q);
            if (q !== "" && tier === 0)
                continue;
            scored.push({
                item: item,
                tier: tier,
                frecency: usage.value(launched[item.id], now),
                typed: q.length / Math.max(1, item.keys.name.length)
            });
        }
        scored.sort((a, b) => a.tier - b.tier || b.frecency - a.frecency || b.typed - a.typed || a.item.name.localeCompare(b.item.name));
        return scored.slice(0, 50).map(s => s.item);
    }

    // { name, generic }: [start, end) ranges (Match.ranges)
    function ranges(keys: var, query: string): var {
        return Match.ranges(keys, Match.fold(query.trim()));
    }

    function actionsMatching(item: var, query: string): var {
        const q = Match.fold(query.trim());
        return item.actions.filter(a => q === "" || Match.fold(a.name).includes(q));
    }

    // A terminal app runs inside launcher.terminal; a failed start notifies
    function launch(item: var): void {
        const e = item.entry;
        if (!e)
            return;
        usage.bump(item.id, item.name);
        Launch.run(e.command, {
            id: item.id,
            name: item.name,
            workingDirectory: e.workingDirectory,
            terminal: e.runInTerminal ? root.terminal() : null,
            watch: "app",
            icon: item.icon
        });
    }

    // Actions have no Terminal key of their own: the app's applies
    function launchAction(item: var, action: var): void {
        const e = item.entry;
        if (!e || !action)
            return;
        usage.bump(item.id, item.name);
        Launch.run(action.command, {
            id: item.id,
            name: `${item.name}: ${action.name}`,
            workingDirectory: e.workingDirectory,
            terminal: e.runInTerminal ? root.terminal() : null,
            watch: "app",
            icon: item.icon
        });
    }

    // launcher.terminal around a command (terminalFor); warns once when it is the default and
    // xdg-terminal-exec is missing
    function terminal(): var {
        const text = Settings.values.launcher.terminal;
        if (text.trim() === "xdg-terminal-exec" && !Tools.available("xdg-terminal-exec"))
            Log.warnOnce("launch", "terminal", "an app needs a terminal: install xdg-terminal-exec or set launcher.terminal");
        return terminalFor(text);
    }

    // The argv start that runs a command inside `text`, a shell command line: `sh -c 'exec <text> "$@"' sh`,
    // the command's words appended as they are. sh reads `text` (quotes, $variables, ~, globs), never the
    // command.
    function terminalFor(text: string): var {
        return ["sh", "-c", `exec ${text} "$@"`, "sh"];
    }

    // With sh, in $HOME (`terminal`: inside launcher.terminal, else output to the
    // journal). A leading space leaves no trace of the text: not kept for Recent,
    // not logged, named "Command", its failure notice not saved.
    function runCommand(text: string, terminal: bool): void {
        const cmd = text.trim();
        if (cmd === "")
            return;
        const keep = !text.startsWith(" ");
        usage.remember(text);
        Launch.run(["sh", "-c", cmd], {
            id: "run",
            name: keep ? cmd : "Command",
            keep: keep,
            terminal: terminal ? root.terminal() : null,
            journal: !terminal,
            watch: "command",
            icon: "utilities-terminal"
        });
    }
}

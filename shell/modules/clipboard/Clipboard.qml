pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

import qs.lib
import qs.services

import "Clip.js" as Clip

// Clipboard history in cliphist databases, filled by the shell's own watcher
// (`wl-paste --watch` running clipboard.sh: umask 077, the user's cliphist settings
// ignored; password manager copies never stored). Session history lives in RAM
// ($XDG_RUNTIME_DIR), pinned entries in $XDG_STATE_HOME. Ids change on a re-copy:
// an entry is good until the next refresh.
Singleton {
    id: root

    readonly property var config: Settings.values.clipboard

    property var entries: []
    property var pinned: []
    property bool loaded: false

    // Set by ClipboardView; a paste waits for islandFocused to go false
    property bool viewing: false
    property bool islandFocused: false

    // { <key>: path } ("" when decoding failed); the files take RAM, so only while the panel is open
    property var thumbnails: ({})
    property var files: ({})

    readonly property string script: Quickshell.shellPath("modules/clipboard/clipboard.sh")
    readonly property string runtimeBase: Quickshell.env("XDG_RUNTIME_DIR") ?? ""
    readonly property string stateDir: Paths.state
    // Without XDG_RUNTIME_DIR: under the state folder
    readonly property string runDir: runtimeBase !== "" ? runtimeBase + "/myelin" : stateDir + "/run"
    readonly property string historyDb: (config.history === "persistent" ? stateDir : runDir) + "/clipboard.db"
    readonly property string pinnedDb: stateDir + "/clipboard-pinned.db"
    // What the last clipboard event stored (clipboard.sh's clear rule)
    readonly property string stateFile: runDir + "/clipboard-last"
    readonly property string thumbDir: runDir + "/clipboard-images"

    property bool ready: false

    // Off: the watcher stops and the lists are not read again
    readonly property bool moduleOn: Settings.moduleOn("clipboard")
    readonly property bool watching: ready && moduleOn && config.watch
    readonly property int historyMax: config.max
    readonly property var watchCommand: ["wl-paste", "--watch", "sh", script, "watch", historyDb, stateFile, String(historyMax), String(config.maxImages), config.images ? "1" : "0", runDir]

    readonly property var keyArgs: ({
            "shift-insert": ["-M", "shift", "-k", "Insert", "-m", "shift"],
            "ctrl-v": ["-M", "ctrl", "v", "-m", "ctrl"],
            "ctrl-shift-v": ["-M", "ctrl", "-M", "shift", "v", "-m", "shift", "-m", "ctrl"]
        })

    function search(query: string): var {
        return Clip.search(entries, pinned, query);
    }

    function ranges(entry: var, query: string): var {
        return Clip.ranges(entry, query);
    }

    function kindOf(entry: var): string {
        return Clip.kindOf(entry, files);
    }

    function dbPath(db: string): string {
        return db === "pinned" ? pinnedDb : historyDb;
    }

    function mimeOf(entry: var): string {
        return entry.kind === "image" ? "image/" + entry.fmt : "text/plain;charset=utf-8";
    }

    // With `paste`, pastes into the window that gets the keyboard once the island closed
    function pick(entry: var, paste: bool): void {
        focusWait.stop();
        pasteTimer.stop();
        pasteEntry = null;
        // A placeholder's bytes are not the image
        if (entry.kind === "large") {
            console.warn("clipboard: entry", entry.key, "is an image that was too large to keep; nothing copied");
            return;
        }
        run(["copy", dbPath(entry.db), entry.id, mimeOf(entry), runDir], code => {
            if (code !== 0) {
                console.warn("clipboard: entry", entry.key, "could not be copied; nothing pasted");
                refresh();
                return;
            }
            if (paste) {
                pasteEntry = entry;
                focusWaited = 0;
                focusWait.start();
            }
        });
    }

    // `done(key)` gets the pinned copy's key before the lists are read again
    function pin(entry: var, done: var): void {
        if (entry.db === "pinned")
            return;
        run(["pin", historyDb, pinnedDb, entry.id, runDir], (code, out) => {
            const id = out.trim();
            if (code === 0 && /^[0-9]+$/.test(id) && done)
                done(Clip.keyOf("pinned", id));
            refresh();
        });
    }

    // Back on top of the history when it has gone from there
    function unpin(entry: var): void {
        if (entry.db === "pinned")
            run(["unpin", historyDb, pinnedDb, entry.id, runDir, String(historyMax), String(config.maxImages)], () => refresh());
    }

    function remove(entry: var): void {
        run(["delete", dbPath(entry.db), entry.id], () => refresh());
    }

    function clearHistory(): void {
        run(["wipe", historyDb], () => refresh());
    }

    function refresh(): void {
        if (!ready)
            return;
        historyList.load(historyDb);
        pinnedList.load(pinnedDb);
    }

    // Only cliphist's "please store something first" means empty; other failures keep the entries
    function listed(db: string, code: int, out: string, err: string): bool {
        if (code !== 0 && !err.includes("please store something first")) {
            console.warn(`clipboard: listing the ${db} entries failed: ${err.trim()}`);
            return false;
        }
        const list = code === 0 ? Clip.parse(out, db, db === "pinned" ? pinned : entries) : [];
        if (db === "pinned")
            pinned = list;
        else
            entries = list;
        loaded = true;
        dropThumbnails();
        checkFiles();
        return true;
    }

    // In a process of its own (a hung network mount delays nothing); after existsTimeout what was found counts
    function checkFiles(): void {
        if (existsJob.running) {
            existsJob.again = true;
            return;
        }
        const keys = {};
        for (const e of entries.concat(pinned)) {
            if (e.path === "")
                continue;
            const p = Paths.expand(e.path);
            keys[p] = (keys[p] ?? []).concat([e.key]);
        }
        const paths = Object.keys(keys);
        if (paths.length === 0) {
            files = {};
            return;
        }
        existsJob.keys = keys;
        existsJob.command = ["timeout", String(existsTimeout), "sh", script, "exists"].concat(paths);
        existsJob.running = true;
    }
    readonly property int existsTimeout: 2

    function dropThumbnails(): void {
        const live = new Set(entries.concat(pinned).map(e => e.key));
        wanted = wanted.filter(e => live.has(e.key));
        const keep = {};
        const gone = [];
        for (const key of Object.keys(thumbnails)) {
            if (live.has(key))
                keep[key] = thumbnails[key];
            else if (thumbnails[key] !== "")
                gone.push(thumbnails[key]);
        }
        if (Object.keys(keep).length === Object.keys(thumbnails).length)
            return;
        thumbnails = keep;
        if (gone.length > 0)
            run(["remove"].concat(gone), null);
    }

    // Decoded once while the panel is open, one at a time
    function requestThumbnail(entry: var): void {
        if (entry.kind !== "image")
            return;
        if (!wanted.some(e => e.key === entry.key))
            wanted = wanted.concat([entry]);
        if (!viewing || entry.key in thumbnails || thumbQueue.some(e => e.key === entry.key) || thumbJob.entry?.key === entry.key)
            return;
        thumbQueue = thumbQueue.concat([entry]);
        nextThumbnail();
    }
    property var thumbQueue: []
    property var wanted: []

    // The panel closed: every thumbnail file goes; decodes wait until the folder is empty
    function emptyThumbnails(): void {
        thumbQueue = [];
        thumbnails = {};
        emptying = true;
        run(["empty", thumbDir], () => {
            emptying = false;
            nextThumbnail();
        });
    }
    property bool emptying: false

    function nextThumbnail(): void {
        if (thumbJob.busy || thumbQueue.length === 0 || !ready || !viewing || emptying)
            return;
        const e = thumbQueue[0];
        thumbQueue = thumbQueue.slice(1);
        thumbJob.entry = e;
        thumbJob.file = `${thumbDir}/${e.key}.${e.fmt}`;
        thumbJob.command = ["sh", script, "thumb", dbPath(e.db), e.id, thumbJob.file];
        thumbJob.run();
    }

    // One at a time; `done(code, stdout, stderr)` after. A failure is logged unless `quiet`.
    function run(args: var, done: var, quiet: bool): void {
        jobs = jobs.concat([
            {
                args: args,
                done: done,
                quiet: quiet ?? false
            }
        ]);
        nextJob();
    }
    property var jobs: []

    function nextJob(): void {
        if (job.busy || job.current !== null || jobs.length === 0)
            return;
        job.current = jobs[0];
        jobs = jobs.slice(1);
        job.command = ["sh", script].concat(job.current.args);
        job.run();
    }

    function pasteKeys(entry: var): string {
        return config.pasteKeys !== "auto" ? config.pasteKeys : autoKeys(entry);
    }

    // Ctrl+Shift+V in a terminal (clipboard.terminals), else and for an image Ctrl+V
    function autoKeys(entry: var): string {
        if (entry.kind === "image")
            return "ctrl-v";
        const top = ToplevelManager.activeToplevel;
        const app = top ? top.appId.toLowerCase() : "";
        return config.terminals.some(t => t.toLowerCase() === app) && app !== "" ? "ctrl-shift-v" : "ctrl-v";
    }

    // No window had the focus before the island (empty workspace): copied only.
    // Shift+Insert first puts the entry on PRIMARY; when that fails the autoKeys go
    // instead (a terminal would paste an older PRIMARY).
    function sendPaste(): void {
        const entry = pasteEntry;
        pasteEntry = null;
        if (!entry)
            return;
        if (!Compositor.hasWindow(Compositor.focusedOutput)) {
            console.info("clipboard: no window, copied only");
            return;
        }
        const keys = pasteKeys(entry);
        if (keys === "shift-insert")
            run(["primary", mimeOf(entry), runDir], (code, out, err) => {
                if (code === 0) {
                    typeKeys(keys);
                    return;
                }
                const instead = autoKeys(entry);
                if (!primaryWarned) {
                    primaryWarned = true;
                    console.warn(`clipboard: the PRIMARY selection could not be set (exit ${code}${err.trim() ? ": " + err.trim() : ""}); pasting with the "auto" keys (Ctrl+V, Ctrl+Shift+V in a terminal) instead of Shift+Insert`);
                }
                typeKeys(instead);
            }, true);
        else
            typeKeys(keys);
    }
    property bool primaryWarned: false

    function typeKeys(keys: string): void {
        wtype.command = ["wtype"].concat(keyArgs[keys]);
        wtype.running = true;
    }

    property var pasteEntry: null
    property int focusWaited: 0

    function syncWatcher(): void {
        watchRetry.stop();
        if (!watching) {
            if (watcher.running) {
                watcher.expectedStop = true;
                watcher.running = false;
            }
            return;
        }
        if (watcher.running) {
            if (JSON.stringify(watcher.command) === JSON.stringify(watchCommand))
                return;
            watcher.expectedStop = true;
            watcher.running = false;
        }
        watcher.didStart = false;
        watcher.command = watchCommand;
        watcher.running = true;
    }

    // Ended on its own: retries from 1 s backing off to a minute; not found: no retry until the settings change
    function watcherStopped(): void {
        if (watcher.expectedStop) {
            watcher.expectedStop = false;
            return;
        }
        if (!watching)
            return;
        if (!watcher.didStart) {
            console.warn("clipboard: wl-paste not found, no clipboard history");
            return;
        }
        if (Date.now() - watcher.startedAt > 10000)
            watcher.failures = 0;
        watcher.failures++;
        if (watcher.failures === 1)
            console.warn(`clipboard: wl-paste stopped${watcher.lastError ? ": " + watcher.lastError : ""}; restarting`);
        watchRetry.interval = Math.min(60000, 1000 * Math.pow(2, watcher.failures - 1));
        watchRetry.restart();
    }

    onWatchCommandChanged: Qt.callLater(syncWatcher)
    onWatchingChanged: Qt.callLater(syncWatcher)
    // Another db's ids can equal the old one's: forget the old entries and thumbnails first
    onHistoryDbChanged: {
        entries = [];
        dropThumbnails();
        refresh();
    }
    onViewingChanged: {
        if (viewing) {
            refresh();
            for (const e of wanted)
                requestThumbnail(e);
        } else {
            emptyThumbnails();
        }
    }

    Component.onCompleted: {
        if (runtimeBase === "")
            console.warn("clipboard: XDG_RUNTIME_DIR is not set; the session history goes to", runDir);
        run(["init", runDir, stateDir, thumbDir], code => {
            if (code !== 0)
                console.warn("clipboard: could not create", runDir, "or", stateDir);
        });
        run(["empty", thumbDir], () => {
            ready = true;
            refresh();
            nextThumbnail();
        });
    }

    Process {
        id: watcher

        property bool didStart: false
        property real startedAt: 0
        property int failures: 0
        property bool expectedStop: false
        property string lastError: ""

        onStarted: {
            didStart = true;
            startedAt = Date.now();
            lastError = "";
        }
        onRunningChanged: if (!running)
            root.watcherStopped()

        // One line per clipboard event (what happened, never the content)
        stdout: SplitParser {
            onRead: line => {
                console.info("clipboard:", line);
                if (/^(stored|cleared) /.test(line) && root.viewing)
                    changed.restart();
            }
        }
        stderr: SplitParser {
            onRead: line => {
                watcher.lastError = line;
                console.warn("clipboard:", line);
            }
        }
    }

    Timer {
        id: watchRetry

        onTriggered: if (root.watching && !watcher.running) {
            watcher.didStart = false;
            watcher.command = root.watchCommand;
            watcher.running = true;
        }
    }

    Timer {
        id: changed

        interval: 150
        onTriggered: root.refresh()
    }

    component Lister: Process {
        id: lister

        required property string db
        property bool again: false
        property string path: ""
        property int code: -1
        // A failed list runs once more after 300 ms
        property int retries: 1
        property Timer retry: Timer {
            interval: 300
            onTriggered: lister.load(root.dbPath(lister.db))
        }

        function load(p: string): void {
            // The module turned off: the history files stay unread
            if (!root.moduleOn)
                return;
            if (running) {
                again = true;
                return;
            }
            path = p;
            code = -1;
            command = ["sh", root.script, "list", p];
            running = true;
        }

        onExited: c => code = c
        onRunningChanged: {
            if (running)
                return;
            // A list of a database the settings moved away from counts for nothing
            if (path === root.dbPath(db)) {
                if (root.listed(db, code, out.text, err.text)) {
                    retries = 1;
                } else if (retries > 0 && !again) {
                    retries--;
                    retry.restart();
                }
            }
            if (again) {
                again = false;
                Qt.callLater(() => lister.load(root.dbPath(lister.db)));
            }
        }

        stdout: StdioCollector {
            id: out
        }
        stderr: StdioCollector {
            id: err
        }
    }

    Lister {
        id: historyList

        db: "history"
    }

    Lister {
        id: pinnedList

        db: "pinned"
    }

    // (code -1: the helper didn't start)
    Job {
        id: job

        property var current: null

        onFinished: (code, out, err) => {
            if (current === null)
                return;
            const done = current;
            current = null;
            if (code !== 0 && !done.quiet)
                console.warn(`clipboard: ${done.args[0]} failed${err.trim() ? ": " + err.trim() : ""}`);
            if (done.done)
                done.done(code, out, err);
            Qt.callLater(root.nextJob);
        }
    }

    Job {
        id: thumbJob

        property var entry: null
        property string file: ""

        onFinished: code => {
            if (entry === null)
                return;
            if (root.viewing) {
                const t = Object.assign({}, root.thumbnails);
                t[entry.key] = code === 0 ? file : "";
                root.thumbnails = t;
            } else if (code === 0) {
                root.run(["remove", file], null);
            }
            entry = null;
            Qt.callLater(root.nextThumbnail);
        }
    }

    Process {
        id: existsJob

        property var keys: ({})
        property bool again: false
        property int code: -1

        onStarted: code = -1
        onExited: c => code = c
        onRunningChanged: {
            if (running)
                return;
            const found = {};
            for (const p of existsOut.text.split("\n")) {
                for (const k of keys[p] ?? [])
                    found[k] = true;
            }
            root.files = found;
            if (code === 124)
                console.warn(`clipboard: checking which copied paths exist took over ${root.existsTimeout} s; the rest show as text`);
            else if (code !== 0)
                console.warn("clipboard: checking which copied paths exist failed (exit " + code + ")");
            if (again) {
                again = false;
                Qt.callLater(root.checkFiles);
            }
        }

        stdout: StdioCollector {
            id: existsOut
        }
    }

    // Waits for the island to give the keyboard back and the focus to return to the
    // window it came from (else keys and terminal check hit the window below);
    // only the island's part counts towards the 1 s
    Timer {
        id: focusWait

        interval: 20
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!root.islandFocused) {
                if (Compositor.restoreTarget !== "")
                    return;
                stop();
                pasteTimer.interval = root.config.pasteDelay;
                pasteTimer.start();
                return;
            }
            root.focusWaited += interval;
            if (root.focusWaited >= 1000) {
                stop();
                root.pasteEntry = null;
                console.warn("clipboard: the island kept the keyboard; copied, not pasted");
            }
        }
    }

    Timer {
        id: pasteTimer

        onTriggered: root.sendPaste()
    }

    Process {
        id: wtype

        property bool warned: false

        onExited: code => {
            if (code !== 0 && !warned) {
                warned = true;
                console.warn("clipboard: wtype failed (exit " + code + "); copied, not pasted");
            }
        }
        stderr: SplitParser {
            onRead: line => console.warn("clipboard: wtype:", line)
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.lib

import "../../lib/Json.js" as Json

// Files of Notifications:
// - $XDG_STATE_HOME/myelin/notifications.json (else ~/.local/state/myelin/): the history with
//   message texts, only while notifications.history.persist is on (off deletes it and the images).
// - $XDG_STATE_HOME/myelin/notifications-state.json: Do not disturb, always kept.
// - $XDG_CACHE_HOME/myelin/notification-images/ (else ~/.cache/myelin/): a small copy of each
//   entry's image (image-data dies with the notification, screenshot tools overwrite their file).
//
// Folders are made 0700 and files 600 before the first write (FileView would use the umask);
// later writes keep the mode. A file that isn't in its format is left as it is and never written.
// Nothing here logs a notification's text.
Scope {
    id: root

    property bool persist: true
    // Called once a file was read: with the history's entries ([entry fields], [] for none, null when
    // the file isn't a history: nothing restored, its images kept) and the
    // state ({ dnd, dndUntil }, {} for none). Callbacks, not signals: a signal's var argument arrives
    // as a QVariant copy.
    property var restoreHistory: entries => {}
    property var restoreState: state => {}

    readonly property string stateDir: Paths.state
    readonly property string imageDir: Paths.cache + "/notification-images"
    readonly property string historyPath: stateDir + "/notifications.json"
    readonly property string statePath: stateDir + "/notifications-state.json"

    // Folders and files exist with their modes and the files were read; nothing is written
    // before, so an early save can't wipe the history
    readonly property bool ready: prepared && stateFile.ready && (!persist || historyFile.ready)
    property bool prepared: false

    // The latest data handed over; a save is written on the next event-loop turn, shared by that
    // turn's changes (StateFile). Never wait longer: a reload or exit interrupts the engine before
    // cleanup code could write, losing the change (a dismissed entry would come back).
    property var historyData: null
    property var stateData: null

    function saveHistory(entries: var): void {
        if (!persist)
            return;
        historyData = entries;
        historyFile.save();
    }

    function saveState(state: var): void {
        stateData = state;
        stateFile.save();
    }

    // Writes pending saves, blocking. Best effort: on reload or exit the engine is usually
    // interrupted before this runs.
    function flush(): void {
        historyFile.flush();
        stateFile.flush();
    }

    // Image files to delete in one go
    property list<string> doomed: []

    function deleteImage(path: string): void {
        // Only files in the image folder, even if the history file was edited by hand
        if (path === "" || !path.startsWith(imageDir + "/") || path.includes("/../"))
            return;
        doomed = [...doomed, path];
        Qt.callLater(deleteDoomed);
    }

    function deleteDoomed(): void {
        if (doomed.length === 0 || remover.busy)
            return;
        remover.command = ["rm", "-f", "--", ...doomed];
        doomed = [];
        remover.run();
    }

    // Deletes image files not in `keep` (a crash or reload can leave some behind)
    function sweepImages(keep: var): void {
        sweepKeep = keep;
        sweeper.run();
    }
    property var sweepKeep: []

    // Saves a small copy of image URL `source`; `done` gets the path, or "" on failure
    function saveImage(source: string, name: string, done: var): void {
        if (!persist || source === "")
            return;
        jobs = [...jobs,
            {
                source: source,
                path: `${imageDir}/${name}.png`,
                done: done
            }
        ];
        Qt.callLater(nextJob);
    }

    property var jobs: []
    property var job: null

    function nextJob(): void {
        if (job !== null || jobs.length === 0 || !ready)
            return;
        job = jobs[0];
        jobs = jobs.slice(1);
        jobTimer.restart();
    }

    function finishJob(path: string): void {
        if (job === null)
            return;
        const done = job.done;
        job = null;
        jobTimer.stop();
        done(path);
        Qt.callLater(nextJob);
    }

    function grab(image: Image): void {
        if (job === null || image.status !== Image.Ready)
            return;
        const current = job;
        const ok = image.grabToImage(result => {
            if (job === current)
                finishJob(result.saveToFile(current.path) ? current.path : "");
        }, Qt.size(root.imageSize, root.imageSize));
        if (!ok)
            finishJob("");
    }

    readonly property int imageSize: 96

    onPersistChanged: {
        if (persist) {
            prepared = false;
            runPrepare();
        } else {
            historyData = null;
            jobs = [];
            finishJob("");
            historyFile.path = "";
            dropper.run();
        }
    }

    // The state folder 0700 even when present (Quickshell makes it with the umask) and the image
    // folder 0700, missing files empty 600; then the files load. Built here, not bound: a binding on
    // `persist` may update after onPersistChanged ran, and the old list would create the history
    // file again.
    function runPrepare(): void {
        const persisting = persist;
        let left = persisting ? 2 : 1;
        let failed = false;
        const done = code => {
            failed = failed || code !== 0;
            if (--left > 0)
                return;
            if (failed)
                console.warn("notifications: could not create", root.stateDir, "or", root.imageDir);
            stateFile.path = root.statePath;
            if (root.persist)
                historyFile.path = root.historyPath;
            root.prepared = true;
        };
        Paths.prepare(stateDir, persisting ? [statePath, historyPath] : [statePath], done);
        if (persisting)
            Paths.prepare(imageDir, [], done);
    }

    Component.onCompleted: runPrepare()
    Component.onDestruction: flush()

    // Persist turned off
    Job {
        id: dropper

        command: ["rm", "-rf", "--", root.historyPath, root.imageDir]
    }

    Job {
        id: remover

        onFinished: Qt.callLater(root.deleteDoomed)
    }

    Job {
        id: sweeper

        command: ["find", root.imageDir, "-maxdepth", "1", "-type", "f"]
        onFinished: (code, out) => {
            for (const path of out.split("\n")) {
                if (path !== "" && !root.sweepKeep.includes(path))
                    root.deleteImage(path);
            }
        }
    }

    // Writes saves made before the files were read
    onReadyChanged: {
        if (!ready)
            return;
        if (persist && historyData !== null)
            historyFile.save();
        if (stateData !== null)
            stateFile.save();
        Qt.callLater(nextJob);
    }

    // The history file's entries: [] for an empty file, null when it isn't a history
    function parseHistory(text: string): var {
        if (text.trim() === "")
            return [];
        const data = Json.parse(text);
        return data !== null && typeof data === "object" && Array.isArray(data.entries) ? data.entries : null;
    }

    function historyLoaded(entries: var): void {
        if (entries === null)
            console.warn("notifications:", historyPath, "is not a notification history; the history isn't saved until the file is fixed or removed");
        restoreHistory(entries);
    }

    // The state file's object: {} for an empty file, null when it isn't one
    function parseState(text: string): var {
        if (text.trim() === "")
            return {};
        const data = Json.parse(text);
        return data !== null && typeof data === "object" && !Array.isArray(data) ? data : null;
    }

    function stateLoaded(state: var): void {
        if (state === null)
            console.warn("notifications:", statePath, "is not a notification state file; Do not disturb isn't saved until the file is fixed or removed");
        restoreState(state ?? {});
    }

    StateFile {
        id: historyFile

        parse: text => root.parseHistory(text)
        serialize: () => JSON.stringify({
                version: 1,
                entries: root.historyData
            })
        loaded: value => root.historyLoaded(value)
    }

    StateFile {
        id: stateFile

        parse: text => root.parseState(text)
        serialize: () => JSON.stringify(root.stateData)
        loaded: value => root.stateLoaded(value)
    }

    // A grab that never finishes (image never loads, surface never drawn)
    Timer {
        id: jobTimer

        interval: 5000
        onTriggered: root.finishJob("")
    }

    // grabToImage renders only items in a window being drawn. This 1 px transparent layer surface
    // takes no input and exists only while images wait (fresh each time, so a removed monitor
    // can't leave a dead one); the image is drawn in it invisibly at the saved size.
    LazyLoader {
        active: root.job !== null || root.jobs.length > 0

        // qmllint disable uncreatable-type
        PanelWindow {
            // qmllint enable uncreatable-type
            implicitWidth: 1
            implicitHeight: 1
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            // Above fullscreen windows, so the compositor keeps drawing it
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "myelin-grab"
            mask: Region {}

            Image {
                id: picture

                width: root.imageSize
                height: root.imageSize
                opacity: 0
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(root.imageSize, root.imageSize)
                source: root.job !== null ? root.job.source : ""
                onStatusChanged: {
                    if (status === Image.Ready)
                        root.grab(picture);
                    else if (status === Image.Error)
                        root.finishJob("");
                }
            }
        }
    }
}

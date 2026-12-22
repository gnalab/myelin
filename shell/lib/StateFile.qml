pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// A file the shell keeps its own state in, read once and written whole; the user gives parse(),
// serialize() and loaded(). Nothing is written before the file was read, and a file parse() refuses is
// never written (`broken`). A missing or unreadable file reads as "", which parse() takes as an empty
// value. The user makes the folder and file (Paths.prepare) before it sets `path`; a new `path` (also
// "") is read afresh and drops a save not written yet.
// Not a FileView with a JsonAdapter: JsonAdapter overwrites a file it can't parse (and sorts keys).
// Imports only QtQuick, QtQml and Quickshell: every layer may use it.
Scope {
    id: root

    // The file; reading starts once it is set
    property string path: ""
    // text -> data ("" -> an empty value), or null when the text can't be read as such
    property var parse: text => null
    // -> the text to write
    property var serialize: () => ""
    // data -> nothing: takes parse()'s result (null: broken) and merges what came before; `ready` follows.
    // A callback, not a signal: a signal's var argument arrives as a QVariant copy (keys sorted, an array
    // no Array), which would reorder the keys the file is written with.
    property var loaded: value => {}

    // The file was read and loaded() ran; save() writes only then
    property bool ready: false
    // parse() refused the file: it is never written
    property bool broken: false

    // Writes serialize() on the next turn of the event loop, once for all calls in a turn; not while the
    // file is unread or broken
    function save(): void {
        saveTimer.restart();
    }

    // Writes a save not written yet at once and waits for it; later saves wait for their writes too.
    // For the user's Component.onDestruction: a reload or exit would drop the next turn's write.
    function flush(): void {
        file.blockWrites = true;
        if (saveTimer.running) {
            saveTimer.stop();
            write();
        }
    }

    function write(): void {
        if (ready && !broken)
            file.setText(serialize());
    }

    function read(text: string): void {
        const value = root.parse(text);
        root.broken = value === null;
        root.loaded(value);
        root.ready = true;
    }

    onPathChanged: {
        saveTimer.stop();
        ready = false;
        broken = false;
    }

    FileView {
        id: file

        path: root.path
        // Only this shell writes it
        watchChanges: false
        printErrors: false
        onLoaded: root.read(text())
        onLoadFailed: root.read("")
    }

    Timer {
        id: saveTimer

        interval: 0
        onTriggered: root.write()
    }
}

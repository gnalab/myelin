pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

// Warnings in the shell's log.
// Imports only QtQuick, QtQml and Quickshell: every layer may use it.
Singleton {
    readonly property var warned: new Map()

    // Logs "<tag>: <text>" the first time `key` comes with `tag`; the same key under another tag warns again
    function warnOnce(tag: string, key: string, text: string): void {
        let keys = warned.get(tag);
        if (keys === undefined) {
            keys = new Set();
            warned.set(tag, keys);
        }
        if (keys.has(key))
            return;
        keys.add(key);
        console.warn(tag + ":", text);
    }
}

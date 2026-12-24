//@ pragma StateDir $BASE/myelin
// The settings check's shell.qml over config.sh's light config (no other service starts). Reads
// MYELIN_SETTINGS_CHECK, writes to MYELIN_SETTINGS_RESULT "checked", then one line each: "module: "
// (key rule breaks), "problem: " (Settings.problems()), "warning: " (Settings.warnings()); then quits.

import QtQuick
import Quickshell
import Quickshell.Io

import qs.settings

ShellRoot {
    id: root

    FileView {
        id: input

        path: Quickshell.env("MYELIN_SETTINGS_CHECK")
        blockLoading: true
    }

    FileView {
        id: result

        path: Quickshell.env("MYELIN_SETTINGS_RESULT")
        blockWrites: true
        printErrors: false
    }

    function lines(): var {
        const out = Settings.schema.problems.map(p => "module: " + p);
        let parsed;
        try {
            parsed = JSON.parse(input.text());
        } catch (e) {
            return out.concat([`problem: not valid JSON (${e.message})`]);
        }
        return out.concat(Settings.problems(parsed).map(p => "problem: " + p), Settings.warnings(parsed).map(p => "warning: " + p));
    }

    // Quitting from Component.onCompleted does nothing; a Timer's tick does
    Timer {
        interval: 0
        running: true
        onTriggered: {
            result.setText(["checked"].concat(root.lines()).map(p => p + "\n").join(""));
            Qt.quit();
        }
    }
}

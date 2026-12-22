//@ pragma StateDir $BASE/myelin
// The shell.qml of the Nix settings check (nix/settings-check.nix), over the
// light config of config.sh: no other service starts (no D-Bus, Wayland or
// tools). Reads the file MYELIN_SETTINGS_CHECK names and writes to
// MYELIN_SETTINGS_RESULT the line "checked", then one line each:
// "module: " + Settings.schema.problems (key rule breaks), "problem: " +
// Settings.problems() of the file, "warning: " + Settings.warnings() (names
// left out of id lists); then quits.

import QtQuick
import Quickshell
import Quickshell.Io

import qs.services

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

//@ pragma StateDir $BASE/myelin
// The plugin's Myelin.Keyboard (the lock screen's Caps Lock) offscreen, with
// no Wayland seat: every instance loads, says unavailable and Caps Lock off,
// and is made and destroyed again without a crash. (test.sh: it logs
// nothing of its own.)
import QtQuick
import Quickshell

import Myelin.Keyboard

import qs.testlib

ShellRoot {
    id: root

    Keyboard {
        id: a
    }
    Keyboard {
        id: b
    }
    Loader {
        id: third

        active: true
        sourceComponent: Keyboard {}
    }

    Runner {
        id: t

        prefix: "keyboard: "
        steps: [
            () => t.hold(300),
            () => {
                t.check("unavailable offscreen", [a.available, b.available], [false, false]);
                t.check("Caps Lock off offscreen", [a.capsLock, b.capsLock], [false, false]);
                t.ok("a third instance loads", third.item !== null && third.item.capsLock === false, String(third.item));
                third.active = false;
                third.active = true;
                t.ok("made again", third.item !== null && third.item.available === false, String(third.item));
                third.active = false;
            },
            () => t.hold(100)
        ]
    }
}

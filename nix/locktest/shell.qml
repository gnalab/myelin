//@ pragma UseQApplication
//@ pragma StateDir $BASE/myelin

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

import qs.lock
import qs.services

// The lock screen alone, for `nix run .#locktest`: nested niri, no system bus (Lock's logind part off).
// Nothing else starts, so lock.background "wallpaper" shows the ground colour. LockScreen is the first
// child, as in the real shell.qml.
ShellRoot {
    LockScreen {
        mainOutput: ""
    }

    // myelin ipc -p <this config> call locktest lock
    IpcHandler {
        target: "locktest"

        function lock(): void {
            Lock.lock();
        }
        function state(): string {
            return JSON.stringify({
                wanted: Lock.wanted,
                active: Lock.active,
                secure: Lock.secure,
                state: Lock.state
            });
        }
        // What a saved file does: a hot reload, which must keep the lock
        function reload(): void {
            Quickshell.reload(false);
        }
    }
}

// Tray module runtime: the `tray` IPC target
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io

Scope {
    // myelin ipc call tray list: "id<TAB>title" per item, hidden ones too (names for tray.hide)
    IpcHandler {
        target: "tray"

        function list(): string {
            return Tray.list();
        }
    }
}

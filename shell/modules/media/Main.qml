// Media module runtime: Bus's media provider and the `media` IPC target
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io

Scope {
    MediaProvider {}

    // myelin ipc call media toggle: acts on Media.player (last used or started), so media keys follow the
    // media view; each call is a use. playerctl keeps its own choice.
    IpcHandler {
        target: "media"

        function toggle(): void {
            Media.togglePlaying();
        }
        function next(): void {
            Media.next();
        }
        function previous(): void {
            Media.previous();
        }
    }
}

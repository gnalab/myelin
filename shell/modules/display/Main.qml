// The display module's runtime, while it is on: the `brightness` IPC target
// of the brightness keys and their peeks
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io

import qs.island
import qs.services

Scope {
    id: root

    // A brightness or keyboard light key peeks with the level it asked for
    // and the device's output (a click on the peek gives that display's row
    // the keys). Changes made elsewhere (another tool, a firmware hotkey)
    // move the sliders but don't peek.
    function peekBrightness(kind: string, device: var): void {
        if (device !== null)
            Peeks.level(kind, {
                level: Brightness.levelOf(device, device.target),
                output: device.output
            });
    }

    // myelin ipc call display up
    // For the brightness keys: up, down and set <percent> change the
    // displays display.keys names (the one on the focused output, or all; a
    // linked one moves the other linked displays with it); keyboardUp and
    // keyboardDown the keyboard light. get lists the levels.
    IpcHandler {
        target: "display"

        function up(): void {
            root.peekBrightness("brightness", Brightness.step(1, Compositor.focusedOutput));
        }
        function down(): void {
            root.peekBrightness("brightness", Brightness.step(-1, Compositor.focusedOutput));
        }
        function set(percent: int): void {
            root.peekBrightness("brightness", Brightness.setPercent(percent, Compositor.focusedOutput));
        }
        function keyboardUp(): void {
            root.peekBrightness("keyboard", Brightness.stepKeyboard(1));
        }
        function keyboardDown(): void {
            root.peekBrightness("keyboard", Brightness.stepKeyboard(-1));
        }
        function get(): string {
            return Brightness.describe();
        }
    }
}

// Wallpaper module runtime: a WallpaperWindow per output, the Bus provider and the `wallpaper` IPC
// target

// Bound: the Variants delegate takes modelData as a required property
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io

import qs.island
import qs.services

Scope {
    Variants {
        model: Quickshell.screens

        WallpaperWindow {
            required property var modelData
            screen: modelData
        }
    }

    WallpaperProvider {}

    // myelin ipc call wallpaper set ~/Pictures/Wallpapers/a.jpg
    // Under perScreen the island's output (setOutput names one), else all. set and setOutput
    // answer "ok" or the path's problem; a file that fails to load only logs a warning.
    IpcHandler {
        target: "wallpaper"

        function set(path: string): string {
            return Wallpapers.set(path, IslandState.output);
        }
        function setOutput(path: string, output: string): string {
            if (!Settings.values.wallpaper.perScreen)
                return "wallpaper.perScreen is off: use set";
            if (!Focus.hasOutput(output))
                return `no output named ${output}`;
            return Wallpapers.set(path, output);
        }
        function next(): void {
            Wallpapers.step(1, IslandState.output);
        }
        function previous(): void {
            Wallpapers.step(-1, IslandState.output);
        }
        function random(): void {
            Wallpapers.random(IslandState.output);
        }
        function get(): string {
            return Wallpapers.pathFor(IslandState.output);
        }
    }
}

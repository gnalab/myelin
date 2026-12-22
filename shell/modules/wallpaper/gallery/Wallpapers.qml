pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.lib
import qs.services

// Gallery fixture for Wallpapers.qml: the world's generated images; sets and previews only recorded
// in `calls`. Gives Bus the wallpaper itself (no Main.qml in the gallery).
//
// world.wallpapers: { exists, items: [{ name, image }], current (index), screens }
Singleton {
    id: root

    readonly property var data: Fixture.world.wallpapers ?? {}

    readonly property bool dirExists: data.exists ?? true
    readonly property var items: dirExists ? (data.items ?? []).map(i => ({
                path: i.image,
                name: i.name
            })) : []
    readonly property string path: items[data.current ?? 0]?.path ?? ""
    readonly property var screens: data.screens ?? []
    readonly property var probes: []
    property var calls: []

    // Same as the real one
    function url(p: string): string {
        return p === "" ? "" : "file://" + p.split("/").map(encodeURIComponent).join("/");
    }

    function pathFor(output: string): string {
        return path;
    }

    function shownFor(output: string): string {
        return path;
    }

    // Same as the real one
    function warnOnce(key: string, text: string): void {
        Log.warnOnce("wallpaper", key, text);
    }

    function set(p: string, output: string): string {
        calls = calls.concat([{
                fn: "set",
                args: [p, output]
            }]);
        return "ok";
    }

    function setAll(p: string): string {
        calls = calls.concat([{
                fn: "setAll",
                args: [p]
            }]);
        return "ok";
    }

    function step(delta: int, output: string): void {
    }

    function random(output: string): void {
    }

    function preview(p: string, output: string): void {
        calls = calls.concat([{
                fn: "preview",
                args: [p, output]
            }]);
    }

    function stopPreview(): void {
        calls = calls.concat([{
                fn: "stopPreview",
                args: []
            }]);
    }

    WallpaperProvider {}
}

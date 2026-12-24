pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.lib

// What one part of the shell gives another without naming it. A provider (WallpaperSource, MediaSource,
// MicSource, NotifySink) registers itself on creation (Bus.wallpaper = <it>); destroyed, the property turns
// null by itself. Without a provider the answers are empty and a posted notification goes nowhere.
Singleton {
    property WallpaperSource wallpaper: null
    property MediaSource media: null
    property MicSource mic: null
    property NotifySink notifications: null

    readonly property bool mediaPlaying: media !== null && media.playing
    // An app records and it is to be shown (the bar's mic glyph)
    readonly property bool micShown: mic !== null && mic.shown
    readonly property list<string> micApps: mic !== null ? mic.apps : []

    // The file URL `output` shows; "" for none
    function wallpaperFor(output: string): string {
        return wallpaper ? wallpaper.urlFor(output) : "";
    }

    // The local path of the wallpaper `output` shows; "" for none
    function wallpaperPathFor(output: string): string {
        return Paths.local(wallpaperFor(output));
    }

    // A notification from the shell itself (fields: Notifications.post); nothing without a provider
    function notify(d: var): void {
        if (notifications)
            notifications.post(d);
    }
}

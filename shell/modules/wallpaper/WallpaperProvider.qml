pragma ComponentBehavior: Bound

import QtQuick

import qs.lib
import qs.services.bus

// Gives Bus each output's wallpaper (lock.background "wallpaper") while the module is on
WallpaperSource {
    id: root

    function urlFor(output: string): string {
        return Paths.url(Wallpapers.pathFor(output));
    }

    Component.onCompleted: Bus.wallpaper = root
}

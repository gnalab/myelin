// Every module's manifest (its Module.qml). Adding a module: add its import
// and its line here, and its lines in Mains.qml, Panels.qml and PartViews.qml
// beside this file when it has a Main.qml, a panel, a section or a bar part.
pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.registry
import qs.modules.clipboard as M_clipboard
import qs.modules.display as M_display
import qs.modules.launcher as M_launcher
import qs.modules.media as M_media
import qs.modules.network as M_network
import qs.modules.notifications as M_notifications
import qs.modules.power as M_power
import qs.modules.server as M_server
import qs.modules.sound as M_sound
import qs.modules.tray as M_tray
import qs.modules.vpn as M_vpn
import qs.modules.wallpaper as M_wallpaper

// Every module's manifest, in folder order (the order means nothing: the
// dock, the bar and the peeks have their own). The only files that import
// modules are the ones of this folder (nix/qmllint.sh checks it).
Singleton {
    readonly property list<ModuleSpec> all: [
        M_clipboard.Module {},
        M_display.Module {},
        M_launcher.Module {},
        M_media.Module {},
        M_network.Module {},
        M_notifications.Module {},
        M_power.Module {},
        M_server.Module {},
        M_sound.Module {},
        M_tray.Module {},
        M_vpn.Module {},
        M_wallpaper.Module {}
    ]

    // The `order` of the module `name`'s section number `index` (its
    // SectionSpec), for that section's view in Panels.qml
    function sectionOrder(name: string, index: int): int {
        return all.find(m => m.name === name).sections[index].order;
    }
}

// Hand-written: a module with a panel adds its import and its Repeater here,
// one with a section of a shared panel its Repeater inside that panel's (see
// Modules.qml).
pragma ComponentBehavior: Bound

import QtQuick

import qs.services
import qs.island.views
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

// Every module panel's view, by its registry id (PanelSpec.name), in
// IslandBody's panel frame next to the core's views. A view exists only
// while its module is on (<module>.enable): its Repeater creates it when
// that turns true and destroys it when it turns false, so a module off
// at start never creates the services its view reads. A shared panel
// (SharedPanelView) holds the sections the modules bring for it, each
// there while its module is on, and is there while any of them is.
// Not a singleton:
// Settings imports this folder, and Qt compiles every singleton of a
// folder it imports.
Item {
    id: root

    // The open panel (IslandBody's): a view is active while it is that one
    property Item current: null

    anchors.fill: parent

    Repeater {
        model: Settings.moduleOn("clipboard") ? 1 : 0

        M_clipboard.ClipboardView {
            id: clipboardView
            viewId: "clipboard"
            active: root.current === clipboardView
        }
    }

    Repeater {
        model: Settings.moduleOn("launcher") ? 1 : 0

        M_launcher.LauncherView {
            id: launcherView
            viewId: "launcher"
            active: root.current === launcherView
        }
    }

    Repeater {
        model: Settings.moduleOn("media") ? 1 : 0

        M_media.MediaView {
            id: mediaView
            viewId: "media"
            active: root.current === mediaView
        }
    }

    Repeater {
        model: Settings.moduleOn("network") ? 1 : 0

        M_network.NetworkView {
            id: networkView
            viewId: "network"
            active: root.current === networkView
        }
    }

    Repeater {
        model: Settings.moduleOn("notifications") ? 1 : 0

        M_notifications.NotificationsView {
            id: notificationsView
            viewId: "notifications"
            active: root.current === notificationsView
        }
    }

    Repeater {
        model: Settings.moduleOn("power") ? 1 : 0

        M_power.PowerView {
            id: powerView
            viewId: "power"
            active: root.current === powerView
        }
    }

    Repeater {
        model: Settings.moduleOn("server") ? 1 : 0

        M_server.ServerView {
            id: serverView
            viewId: "server"
            active: root.current === serverView
        }
    }

    Repeater {
        model: Settings.moduleOn("sound") ? 1 : 0

        M_sound.SoundView {
            id: soundView
            viewId: "sound"
            active: root.current === soundView
        }
    }

    Repeater {
        model: Settings.moduleOn("tray") ? 1 : 0

        M_tray.TrayView {
            id: trayView
            viewId: "tray"
            active: root.current === trayView
        }
    }

    Repeater {
        model: Settings.moduleOn("vpn") ? 1 : 0

        M_vpn.VpnView {
            id: vpnView
            viewId: "vpn"
            active: root.current === vpnView
        }
    }

    Repeater {
        model: Settings.moduleOn("display") || Settings.moduleOn("wallpaper") ? 1 : 0

        SharedPanelView {
            id: lookView
            viewId: "look"
            active: root.current === lookView

            Repeater {
                model: Settings.moduleOn("display") ? 1 : 0

                M_display.KeyboardSection {
                    order: Modules.sectionOrder("display", 0)
                }
            }

            Repeater {
                model: Settings.moduleOn("display") ? 1 : 0

                M_display.DisplaySection {
                    order: Modules.sectionOrder("display", 1)
                }
            }

            Repeater {
                model: Settings.moduleOn("wallpaper") ? 1 : 0

                M_wallpaper.WallpaperSection {
                    order: Modules.sectionOrder("wallpaper", 0)
                }
            }
        }
    }
}

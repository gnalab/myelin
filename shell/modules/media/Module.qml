// Media: the media players (MPRIS) as a panel with a dock icon (the card
// for now playing with its seek bar, chips that pick the current player),
// the `media` IPC target, and whether a player plays (Bus.mediaPlaying, for
// idle.inhibitWhenPlaying).
pragma ComponentBehavior: Bound

import QtQuick

import qs.registry

ModuleSpec {
    name: "media"
    settings: [
        Key {
            key: "media.enable"
            value: true
            label: "Media"
            doc: "MPRIS: the Media panel and its dock icon, the `media` IPC target, and a playing player "
                + "holding the idle stages off (`idle.inhibitWhenPlaying`). `false` turns them off."
        },
        Key {
            key: "media.players"
            value: 3
            min: 1
            max: 20
            integer: true
            label: "Player chips"
            doc: "how many players the media panel shows as chips at most (1 to 20); the rest, and those "
                + "the row has no room for, fold into a `+n` chip that opens them as a menu."
        },
        Key {
            key: "media.hide"
            value: []
            element: "string"
            label: "Hidden players"
            doc: "players never shown, by name in any case: an MPRIS player's identity (`Firefox`), "
                + "desktop entry or bus name (`kdeconnect` for org.mpris.MediaPlayer2.kdeconnect.*). A "
                + "hidden player is no current player for the `media` IPC target, keeps no media dock "
                + "icon under `media.dock` `\"auto\"` and doesn't hold the idle stages off."
        },
        Key {
            key: "media.dock"
            value: "always"
            oneOf: ["always", "auto"]
            label: "Media icon"
            doc: "the media icon: `\"always\"`, or `\"auto\"`: only while a player exists. The media state "
                + "still opens by keybind or IPC without one, and the open panel keeps its icon."
        }
    ]
    panels: [
        PanelSpec {
            name: "media"
            title: "Media"
            icon: "music"
            group: "listen"
            order: 20
            view: Qt.resolvedUrl("MediaView.qml")
        }
    ]
}

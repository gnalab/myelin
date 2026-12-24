pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland

import qs.settings

import "Players.js" as Players

// MPRIS players but those media.hide names, and the current one: the player last used (view action, IPC,
// pick) or last started; before any, the one playing, else the first (Players.current).
Singleton {
    id: root

    // qmllint disable missing-property
    readonly property var players: Players.shown(Mpris.players.values, Settings.values.media.hide)
    // qmllint enable missing-property
    readonly property MprisPlayer player: Players.current(players, p => root.stamps[p.dbusName] ?? 0)
    readonly property MprisPlayer playingPlayer: Players.playing(players)
    readonly property bool available: player !== null
    // { dbusName: n }: when each player was last used or started (a rising count); gone players are forgotten
    property var stamps: ({})
    property int stampCount: 0
    // Set while a view shows the position (the Timer below polls it)
    property bool watchPosition: false

    function stamp(p: var): void {
        if (!p)
            return;
        stampCount++;
        const s = Object.assign({}, stamps);
        s[p.dbusName] = stampCount;
        stamps = s;
    }

    function forget(dbusName: string): void {
        const s = Object.assign({}, stamps);
        delete s[dbusName];
        stamps = s;
    }

    // Stopped, not paused (its row in the Players list)
    function stopped(p: var): bool {
        return p.playbackState === MprisPlaybackState.Stopped;
    }

    function togglePlaying(): void {
        if (Players.can(player).toggle) {
            stamp(player);
            player.togglePlaying();
        }
    }

    function previous(): void {
        if (Players.can(player).previous) {
            stamp(player);
            player.previous();
        }
    }

    function next(): void {
        if (Players.can(player).next) {
            stamp(player);
            player.next();
        }
    }

    function seek(seconds: real): void {
        if (Players.can(player).seek) {
            stamp(player);
            player.position = Math.max(0, Math.min(player.length, seconds));
        }
    }

    // Jumps `seconds` on (back, below 0)
    function seekBy(seconds: real): void {
        if (player)
            seek(player.position + seconds);
    }

    // qmllint disable missing-property
    readonly property var windows: ToplevelManager.toplevels.values
    // qmllint enable missing-property

    // Asks the player and focuses its window (Players.windowOf): niri lets no app focus itself (the ask only
    // marks it urgent)
    function raise(): void {
        if (Players.can(player, windows).raise) {
            stamp(player);
            if (player.canRaise)
                player.raise();
            Players.windowOf(player, windows)?.activate();
        }
    }

    // A pick is a use
    function select(p: var): void {
        if (players.includes(p))
            stamp(p);
    }

    function selectNext(): void {
        select(Players.step(players, player, 1));
    }

    // Every player, ignored ones too: one that starts playing (or plays when it appears) is stamped
    Instantiator {
        model: Mpris.players

        delegate: Connections {
            required property MprisPlayer modelData
            // Kept for onObjectRemoved: the player may be gone by then
            property string dbusName

            target: modelData
            Component.onCompleted: {
                dbusName = modelData.dbusName;
                if (modelData.isPlaying)
                    root.stamp(modelData);
            }

            function onIsPlayingChanged(): void {
                if (modelData.isPlaying)
                    root.stamp(modelData);
            }
        }

        // qmllint disable missing-property
        onObjectRemoved: (index, object) => root.forget(object.dbusName)
        // qmllint enable missing-property
    }

    // MprisPlayer signals a position change only when asked (or on a jump): ask once a second while the
    // position is on screen, and when it opens
    Timer {
        running: root.watchPosition && root.player !== null && root.player.isPlaying
        repeat: true
        interval: 1000
        triggeredOnStart: true
        onTriggered: root.player.positionChanged()
    }
}

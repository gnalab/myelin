pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

import "Players.js" as Players

// Media panel: the current player's card (cover, title, artist · album, seek bar or LIVE), player chips,
// transport. Keys: Space, Left/Right seek by seekStep, Shift+Left/Right change track, Tab the next player.
PanelView {
    id: root

    docked: Settings.values.media.dock === "always" || Media.available || IslandState.mode === "media"

    readonly property var player: Media.player
    readonly property bool reports: Players.timed(player)
    // Metadata can drop out (a browser stream every few seconds): no length, position 0. The last length
    // holds while trackKey stays, and lengthHold ms more.
    readonly property int lengthHold: 3000
    property real heldLength: 0
    property real heldElapsed: 0
    property string heldKey: ""
    readonly property bool holding: !reports && heldLength > 0 && (heldKey === trackKey || holdTimer.running)
    // A stream reporting its running time as its length (browser radio) plays at its end: after lengthHold
    // there it is LIVE until track, player or position changes. Tracks of 10 s or less never count (loops).
    readonly property bool atEnd: reports && player.isPlaying && player.length > 10 && player.position >= player.length - 2
    readonly property bool inside: reports && player.position < player.length - 2
    readonly property string trackKey: player ? player.dbusName + "\n" + player.trackTitle : ""
    property string streamTrack: ""
    readonly property bool stream: streamTrack !== "" && streamTrack === trackKey && !inside
    readonly property bool timed: (reports || holding) && !stream
    // Seconds; 0 unless timed
    readonly property real length: reports ? player.length : holding ? heldLength : 0
    readonly property real elapsed: reports ? Math.min(player.position, player.length) : holding ? (player.position > 0 ? Math.min(player.position, heldLength) : heldElapsed) : 0
    readonly property var can: Players.can(player, Media.windows)
    readonly property var split: Players.split(Media.players, player, Settings.values.media.players)
    // Chips first, then the "+n" Menu's: { text, detail, checkState, dot, player }
    readonly property var playerEntries: split.chips.concat(split.more).map(p => ({
                text: p.identity,
                detail: Players.detail(p, Media.stopped(p)),
                checkState: p === player ? Qt.Checked : Qt.Unchecked,
                dot: Players.background(p, player),
                player: p
            }))
    readonly property int seekStep: 5

    // Asks the player itself: in change handlers `reports` may not have caught up
    function keep(): void {
        if (Players.timed(player)) {
            heldLength = player.length;
            heldElapsed = Math.min(player.position, player.length);
            heldKey = player.dbusName + "\n" + player.trackTitle;
        }
    }
    // Later: `length` and `elapsed` depend on what keep() writes
    onLengthChanged: Qt.callLater(keep)
    onElapsedChanged: Qt.callLater(keep)
    onReportsChanged: keep()
    onPlayerChanged: {
        holdTimer.stop();
        heldLength = 0;
        streamTrack = "";
        keep();
    }

    onAtEndChanged: atEnd ? endTimer.restart() : endTimer.stop()
    onTrackKeyChanged: {
        // The held length outlives its track by lengthHold only
        if (!Players.timed(player) && heldLength > 0)
            holdTimer.restart();
        atEnd ? endTimer.restart() : endTimer.stop();
    }

    Timer {
        id: endTimer

        interval: root.lengthHold
        onTriggered: root.streamTrack = root.trackKey
    }

    // Running: a held length still counts for the next track (`holding`)
    Timer {
        id: holdTimer

        interval: root.lengthHold
    }

    function clock(seconds: real): string {
        const s = Math.floor(seconds);
        const h = Math.floor(s / 3600);
        const m = Math.floor(s / 60) % 60;
        const ss = String(s % 60).padStart(2, "0");
        return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${ss}` : `${m}:${ss}`;
    }

    Binding {
        target: Media
        property: "watchPosition"
        value: root.active
    }

    keys: [
        {
            keys: "Space",
            text: "Play or pause"
        },
        {
            keys: "← →",
            text: `Seek by ${seekStep} s; held: on`
        },
        {
            keys: "Shift+← →",
            text: "The previous or next track"
        },
        {
            keys: "Tab",
            text: "The next player"
        }
    ]
    helpQuestion: true
    helpClosesOnly: true

    onActiveChanged: {
        if (active)
            forceActiveFocus();
    }

    Keys.onPressed: event => {
        if (helpKey(event)) {
            event.accepted = true;
            return;
        }
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return;
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        const arrow = event.key === Qt.Key_Left || event.key === Qt.Key_Right;
        if (!arrow && !(event.key === Qt.Key_Space || event.key === Qt.Key_Tab) || shift && !arrow)
            return;
        event.accepted = true;
        // A held key seeks on; anything else happens once
        if (event.isAutoRepeat && !(arrow && !shift))
            return;
        const forward = event.key === Qt.Key_Right;
        if (event.key === Qt.Key_Space)
            Media.togglePlaying();
        else if (event.key === Qt.Key_Tab)
            Media.selectNext();
        else if (shift)
            forward ? Media.next() : Media.previous();
        else
            Media.seekBy(forward ? seekStep : -seekStep);
    }

    function openMore(): void {
        players.openMore();
    }

    // Play or pause disc; a press takes no keyboard focus
    component PlayDisc: T.Button {
        id: disc

        property string name: ""

        implicitWidth: Theme.playButtonSize
        implicitHeight: implicitWidth
        padding: 0
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        opacity: enabled ? 1 : Theme.disabledOpacity

        Accessible.name: name

        background: Rectangle {
            radius: width / 2
            color: Theme.accent

            HoverFill {
                radius: parent.radius
                color: disc.pressed ? Theme.pressShade : Theme.lift
                shown: disc.hovered || disc.pressed
            }
        }

        // The same box for either icon, so the glyph doesn't shift
        contentItem: Item {
            Icon {
                anchors.centerIn: parent
                width: Theme.iconMedium
                height: Theme.iconMedium
                name: disc.icon.name
                color: Theme.inkOnAccent
            }
        }
    }

    RowLayout {
        id: card

        Layout.fillWidth: true
        spacing: Theme.gapLarge

        Picture {
            id: cover

            implicitWidth: Theme.coverSize
            implicitHeight: Theme.coverSize
            size: "large"
            source: root.player ? root.player.trackArtUrl : ""

            // Focus goes to the raised window, not back where it came from
            TapHandler {
                enabled: root.can.raise
                onTapped: {
                    Media.raise();
                    Focus.focusReturn = "";
                    IslandState.close();
                }
            }

            Icon {
                anchors.centerIn: parent
                visible: !cover.loaded
                name: "music"
                color: Theme.inkMuted
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Theme.gapTight

            ScrollingLabel {
                id: title

                Layout.fillWidth: true
                text: root.player ? root.player.trackTitle : "Nothing playing"
                font.pixelSize: Theme.titleFontSize
                font.weight: root.player ? Font.Medium : Font.Normal

                HoverHandler {
                    id: titleHover
                }

                // Cut short where it can't scroll: the whole title in the caption slot
                CaptionSource {
                    hovered: titleHover.hovered && title.truncated && !Theme.textScroll
                    name: title.text
                }
            }

            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.player ? [root.player.trackArtist, root.player.trackAlbum].filter(t => t).join(" · ") : ""
                role: "secondary"
            }

            SeekBar {
                id: seekBar

                Layout.fillWidth: true
                Layout.topMargin: Theme.gap
                visible: root.timed
                value: root.timed ? root.elapsed / root.length : 0
                seekable: root.can.seek
                onSeeked: value => Media.seek(value * root.length)
            }

            RowLayout {
                Layout.fillWidth: true
                visible: root.timed

                Label {
                    readonly property bool pointed: seekBar.pointerValue >= 0

                    Layout.fillWidth: true
                    text: root.clock(pointed ? seekBar.pointerValue * root.length : root.elapsed)
                    role: "caption"
                    tone: pointed ? "accent" : ""
                    tabular: true
                }

                Label {
                    text: root.clock(root.length)
                    role: "caption"
                    tabular: true
                }
            }

            // Only while a track plays: an idle player (nothing loaded) has no title and no length either
            Pill {
                Layout.topMargin: Theme.gap
                visible: root.player !== null && root.player.isPlaying && root.player.trackTitle !== "" && !root.timed
                kind: "live"
                text: "LIVE"
            }
        }
    }

    // The player's name or chips, then the transport: the panel's last line
    footer: RowLayout {
        id: footerRow

        Layout.fillWidth: true
        visible: root.player !== null
        spacing: Theme.gap

        Label {
            Layout.fillWidth: true
            visible: Media.players.length === 1
            text: root.player ? root.player.identity : ""
            role: "secondary"
        }

        FoldRow {
            id: players

            objectName: "players"
            max: Settings.values.media.players
            menuHost: IslandState
            visible: Media.players.length > 1
            items: root.playerEntries
            keep: root.playerEntries.filter(e => e.player === root.player)

            delegate: Chip {
                property var modelData

                text: modelData?.text ?? ""
                active: modelData?.checkState === Qt.Checked
                dot: modelData?.dot ?? false
                onClicked: Media.select(modelData.player)
            }

            onPicked: e => Media.select(e.player)
        }

        Item {
            Layout.fillWidth: true
            visible: Media.players.length > 1
        }

        IconButton {
            enabled: root.can.previous
            icon.name: "skip-back"
            name: "Previous"
            onClicked: Media.previous()
        }

        PlayDisc {
            icon.name: root.player?.isPlaying ? "pause" : "play"
            name: root.player?.isPlaying ? "Pause" : "Play"
            enabled: root.can.toggle
            onClicked: Media.togglePlaying()
        }

        IconButton {
            enabled: root.can.next
            icon.name: "skip-forward"
            name: "Next"
            onClicked: Media.next()
        }
    }
}

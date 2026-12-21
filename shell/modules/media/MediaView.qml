pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

import "Players.js" as Players

// Media (design "Listen"): one card for the current player (Media.player),
// the panel's main control and an exception to the pieces (design "Scales"
// H): its cover (a large Picture, the music glyph without one; a click
// brings the player's window up and closes the island), the title (scrolls
// back and forth while it doesn't fit; without full motion it is cut short,
// and the pointer on it puts it whole in the bar's caption slot), artist ·
// album, a seek bar with the elapsed time left and the total right (the
// pointer on the bar puts the time under it in the elapsed time's place, in
// the accent), or the LIVE Pill without a length or for a stream playing at
// its length (see atEnd). Under it the player's name, or with several
// players a Chip each (the current one lit, a dot on one playing in the
// background; a click makes it current) in a FoldRow: past media.players
// chips, or past the room the transport leaves, the last ones fold into
// "+n", which opens them as a Menu over the panel (IslandState.openMenu),
// each with its state as detail (a pick makes it current). At the end the
// transport: previous and next (quiet IconButtons) around play/pause (the
// accent disc); what the player can't do is dimmed and takes no clicks.
// Keys: Space plays or pauses, Left and Right seek by seekStep, Shift+Left
// and Right go to the previous and next track, Tab makes the next player
// current.
PanelView {
    id: root

    // A dock icon under media.dock "always", else only while a player exists
    // or this panel is open (it keeps its icon)
    docked: Settings.values.media.dock === "always" || Media.available || IslandState.mode === "media"

    readonly property var player: Media.player
    // The player reports a length now
    readonly property bool reports: Players.timed(player)
    // A player's metadata can drop out (a browser on a stream does every few
    // seconds; on an ad or a video switch it may not come back until play or
    // pause): no length, position 0. The length last reported holds for as
    // long as the track stays the same (by trackKey), and lengthHold ms more
    // after it changed; only then it counts as without one. The place shown
    // is the player's while it has one, else the last reported.
    readonly property int lengthHold: 3000
    property real heldLength: 0
    property real heldElapsed: 0
    // The trackKey heldLength was reported for
    property string heldKey: ""
    readonly property bool holding: !reports && heldLength > 0 && (heldKey === trackKey || holdTimer.running)
    // A stream that reports its running time as its length (a radio in a
    // browser) plays at or past its end: doing so for longer than lengthHold
    // makes it a stream, LIVE until the track or the player changes. A
    // track ends within a second of its end; one of 10 s or less never
    // counts (a short clip looping in a browser sits near its end too).
    // A report that puts the place back inside the track again (a replay, a
    // seek back, an ad over) ends it.
    readonly property bool atEnd: reports && player.isPlaying && player.length > 10 && player.position >= player.length - 2
    readonly property bool inside: reports && player.position < player.length - 2
    readonly property string trackKey: player ? player.dbusName + "\n" + player.trackTitle : ""
    // The trackKey found to be a stream; "" none
    property string streamTrack: ""
    readonly property bool stream: streamTrack !== "" && streamTrack === trackKey && !inside
    readonly property bool timed: (reports || holding) && !stream
    // Seconds; 0 unless timed
    readonly property real length: reports ? player.length : holding ? heldLength : 0
    readonly property real elapsed: reports ? Math.min(player.position, player.length) : holding ? (player.position > 0 ? Math.min(player.position, heldLength) : heldElapsed) : 0
    readonly property var can: Players.can(player, Media.windows)
    // The players as chips and the rest behind "+n" (media.players)
    readonly property var split: Players.split(Media.players, player, Settings.values.media.players)
    // The chips' entries (a Menu's, for the "+n" Menu too), the chips first:
    // { text, detail (its state), checkState (current), dot (playing in the
    // background), player }
    readonly property var playerEntries: split.chips.concat(split.more).map(p => ({
                text: p.identity,
                detail: Players.detail(p, Media.stopped(p)),
                checkState: p === player ? Qt.Checked : Qt.Unchecked,
                dot: Players.background(p, player),
                player: p
            }))
    // Seconds the arrow keys seek
    readonly property int seekStep: 5

    // What the player reports, kept while it reports (a length dropping to
    // 0 is no report, so it never overwrites the one to hold). Asks the
    // player itself: this runs from change handlers, where `reports` and
    // `length` may not have caught up with the change yet
    function keep(): void {
        if (Players.timed(player)) {
            heldLength = player.length;
            heldElapsed = Math.min(player.position, player.length);
            heldKey = player.dbusName + "\n" + player.trackTitle;
        }
    }
    onLengthChanged: keep()
    onElapsedChanged: keep()
    onReportsChanged: keep()
    // Another player: nothing of the last one holds or is a stream
    onPlayerChanged: {
        holdTimer.stop();
        heldLength = 0;
        streamTrack = "";
        keep();
    }

    onAtEndChanged: atEnd ? endTimer.restart() : endTimer.stop()
    onTrackKeyChanged: {
        // The held length outlives its track by lengthHold only (the player
        // asked, as in keep())
        if (!Players.timed(player) && heldLength > 0)
            holdTimer.restart();
        atEnd ? endTimer.restart() : endTimer.stop();
    }

    Timer {
        id: endTimer

        interval: root.lengthHold
        onTriggered: root.streamTrack = root.trackKey
    }

    // Running: a held length still counts for a track it wasn't reported
    // for (`holding`); it ends that by stopping, nothing to clear
    Timer {
        id: holdTimer

        interval: root.lengthHold
    }

    // m:ss, or h:mm:ss from an hour on
    function clock(seconds: real): string {
        const s = Math.floor(seconds);
        const h = Math.floor(s / 3600);
        const m = Math.floor(s / 60) % 60;
        const ss = String(s % 60).padStart(2, "0");
        return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${ss}` : `${m}:${ss}`;
    }

    // The position moves only while it is on screen
    Binding {
        target: Media
        property: "watchPosition"
        value: root.active
    }

    // The view takes the keyboard focus, for the keys below
    onActiveChanged: {
        if (active)
            forceActiveFocus();
    }

    Keys.onPressed: event => {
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

    // The players folded into "+n" as a Menu under `anchor` (that chip;
    // left out: found in the row); a pick makes one current
    function openMore(anchor: var): void {
        const at = anchor ?? players.children.find(c => c.piece === "Chip" && c.visible && c.text === "+" + players.folded.length) ?? null;
        if (at === null || players.folded.length === 0)
            return;
        IslandState.openMenu({
            anchorItem: at,
            entries: players.folded,
            onPick: e => Media.select(e.player)
        });
    }

    // Play/pause: the accent disc (an exception, design "Scales" H)
    component PlayDisc: Rectangle {
        id: disc

        required property string icon
        property string name: ""

        signal clicked

        implicitWidth: Theme.playButtonSize
        implicitHeight: implicitWidth
        radius: width / 2
        color: Theme.accent
        // What the player can't do (the view sets enabled)
        opacity: enabled ? 1 : Theme.disabledOpacity

        Accessible.role: Accessible.Button
        Accessible.name: name

        HoverFill {
            radius: disc.radius
            color: tap.pressed ? Theme.pressShade : Theme.lift
            shown: hover.hovered || tap.pressed
        }

        HoverHandler {
            id: hover
        }

        TapHandler {
            id: tap

            gesturePolicy: TapHandler.WithinBounds
            onTapped: disc.clicked()
        }

        // The same box for either icon, so the glyph doesn't shift
        Icon {
            anchors.centerIn: parent
            width: Theme.iconMedium
            height: Theme.iconMedium
            path: disc.icon
            color: Theme.inkOnAccent
        }
    }

    RowLayout {
        id: card

        Layout.fillWidth: true
        spacing: Theme.gapLarge

        // The cover; the music glyph while there is none or it is still
        // loading
        Picture {
            id: cover

            implicitWidth: Theme.coverSize
            implicitHeight: Theme.coverSize
            size: "large"
            source: root.player ? root.player.trackArtUrl : ""

            // The window comes up and the island closes, its keyboard
            // focus going to that window, not back where it came from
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
                path: Icons.music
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

                // Cut short where it can't scroll: the whole title in the
                // caption slot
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

            // Elapsed (the pointer on the bar or dragging: the time there,
            // in the accent) and total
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

            // No length, or a stream at its length: LIVE in place of the bar
            Pill {
                Layout.topMargin: Theme.gap
                visible: root.player !== null && !root.timed
                kind: "live"
                text: "LIVE"
            }
        }
    }

    RowLayout {
        id: footerRow

        Layout.fillWidth: true
        visible: root.player !== null
        spacing: Theme.gap

        // One player: its name
        Label {
            Layout.fillWidth: true
            visible: Media.players.length === 1
            text: root.player ? root.player.identity : ""
            role: "secondary"
        }

        // Several: the chips, the last ones folded into "+n" (past
        // media.players, or past the room)
        FoldRow {
            id: players

            objectName: "players"
            // No more than media.players chips: the row is at most as wide
            // as they and the "+n" chip are (FoldRow folds by width only)
            Layout.maximumWidth: {
                const n = root.split.chips.length;
                if (root.split.more.length === 0 || slots.length < n)
                    return Infinity;
                let w = moreChip.implicitWidth + n * spacing;
                for (let i = 0; i < n; i++)
                    w += slots[i]?.implicitWidth ?? 0;
                return w;
            }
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

            // Its own Menu would open inside the panel's frame: the
            // island's opens instead, under "+n"
            Connections {
                target: players.menu

                // Later: closing it while its `shown` changes is a binding loop
                function onShownChanged(): void {
                    if (!players.menu.shown)
                        return;
                    const anchor = players.menu.anchor;
                    Qt.callLater(() => {
                        players.menu.close();
                        root.openMore(anchor);
                    });
                }
            }

            // As wide as the "+n" chip (FoldRow's own measure)
            Chip {
                id: moreChip

                visible: false
                text: "+" + root.playerEntries.length
            }
        }

        Item {
            Layout.fillWidth: true
            visible: Media.players.length > 1
        }

        IconButton {
            enabled: root.can.previous
            icon: Icons.skipBack
            name: "Previous"
            onClicked: Media.previous()
        }

        PlayDisc {
            icon: root.player?.isPlaying ? Icons.pause : Icons.play
            name: root.player?.isPlaying ? "Pause" : "Play"
            enabled: root.can.toggle
            onClicked: Media.togglePlaying()
        }

        IconButton {
            enabled: root.can.next
            icon: Icons.skipForward
            name: "Next"
            onClicked: Media.next()
        }
    }
}

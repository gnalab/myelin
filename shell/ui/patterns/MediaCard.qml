pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.ui.widgets

// Now playing: the `art` (a music note while it has none; `artTaps`: a click on it emits artTapped) with,
// coverGap beside it and top-aligned with it, the `title` (scrolls where it doesn't fit), the `detail` line
// rowGap under it, and groupGap under them the seek bar with the elapsed and total times (`timed`, `length`
// and `elapsed` in seconds; the pointer's time in the accent in the elapsed place; a seek emits `seeked` in
// seconds) or the LIVE tag (`live`)
RowLayout {
    id: root

    property string art: ""
    property bool artTaps: false
    property string title: ""
    property string detail: ""
    property bool timed: false
    property real length: 0
    property real elapsed: 0
    property bool seekable: false
    property bool live: false
    // The title under the pointer, cut short
    readonly property bool titleHovered: titleHover.hovered
    readonly property bool titleCut: titleLabel.truncated

    signal artTapped
    signal seeked(seconds: real)

    // 2:05, 1:02:05
    function clock(seconds: real): string {
        const s = Math.floor(seconds);
        const h = Math.floor(s / 3600);
        const m = Math.floor(s / 60) % 60;
        const ss = String(s % 60).padStart(2, "0");
        return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${ss}` : `${m}:${ss}`;
    }

    Layout.fillWidth: true
    spacing: Theme.coverGap

    Picture {
        id: cover

        Layout.alignment: Qt.AlignTop
        implicitWidth: Theme.coverSize
        implicitHeight: Theme.coverSize
        kind: "large"
        source: root.art

        TapHandler {
            enabled: root.artTaps
            onTapped: root.artTapped()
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
        Layout.alignment: Qt.AlignTop
        spacing: 0

        ScrollingLabel {
            id: titleLabel

            Layout.fillWidth: true
            text: root.title
            role: "title"

            HoverHandler {
                id: titleHover
            }
        }

        Label {
            Layout.fillWidth: true
            Layout.topMargin: Theme.rowGap
            visible: text !== ""
            text: root.detail
            role: "secondary"
        }

        SeekBar {
            id: seekBar

            Layout.fillWidth: true
            Layout.topMargin: Theme.groupGap
            visible: root.timed
            value: root.timed ? root.elapsed / root.length : 0
            seekable: root.seekable
            onSeeked: value => root.seeked(value * root.length)
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Theme.rowGap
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

        Pill {
            Layout.topMargin: Theme.groupGap
            visible: root.live
            kind: "live"
            text: "LIVE"
        }
    }
}

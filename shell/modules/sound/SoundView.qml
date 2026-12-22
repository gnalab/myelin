pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme

import "Sinks.js" as Sinks

// Sound (design "Listen"): the panel starts with its main control, the
// default output's volume (a LevelRow in the main form, its icon the mute
// toggle), and under it the output as a chip (its kind's icon, its name, a
// Bluetooth output's battery, a chevron): the header. The chip opens the
// outputs as a Menu over the panel (IslandState.openMenu), the one in use
// checked with its battery as detail; a pick makes another the default.
// The body, its groups parted by Dividers: the microphone while an app
// records (sound.mic; the default input's level in the main form, under
// its section title) and the apps playing audio (one ListBox, a LevelRow in
// the list form each: its icon or a glyph, its name, its mute toggle, its
// own volume; a muted app is dimmed). The rows never light: only a level's
// toggle and its slider do under the pointer. A right click on an app's
// row opens "Play on" as a Menu at the click, "Play on" its title, the
// output the app plays on checked; a pick moves the app there (only with
// pw-metadata and more than one output). Without an output the volume
// greys out, the chip goes and "No output" says why. Past the panel's
// maximum the body is the one scroll: the apps' list unfolds into it, the
// volume and the chip stay. The output sliders go up to sound.max (a mark
// at 100 % above it); the wheel and the arrow keys move every slider by
// sound.step. Every level's value takes typing (a click on it, or Enter on
// its row: 35 sets 35 %). Keys: Up and Down move the keyboard focus between
// the sliders, Left and Right change the focused one (none focused: the
// volume), m mutes it, Enter types its value.
PanelView {
    id: root

    // The dock's speaker: struck out while muted
    dockLive: ({
            path: Audio.muted ? Icons.volumeX : Icons.volume2
        })

    readonly property bool showApps: Audio.apps.length > 0
    readonly property bool showMic: Audio.micShown && Audio.micReady
    readonly property var kindIcons: ({
            headphones: Icons.headphones,
            display: Icons.monitor,
            speaker: Icons.speaker
        })
    readonly property real battery: Audio.ready ? Audio.sinkBattery(Audio.sink) : -1
    // The outputs' Menu shows (opened by the chip)
    readonly property bool outputsOpen: IslandState.menuSpec?.anchorItem === chip

    // The groups bring their own gaps (Divider, Section, LevelRow)
    spacing: 0

    // The outputs' properties and the apps' streams are bound only while
    // this view is open
    Binding {
        target: Audio
        property: "viewing"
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
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            moveFocus(event.key === Qt.Key_Down ? 1 : -1);
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
            // A focused slider takes these itself: here none is, so the volume
            if (!Audio.ready || !focusAt(0))
                return;
            (volumeRow.control as Slider).stepBy(event.key === Qt.Key_Right ? 1 : -1);
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            const i = RowFocus.focused(controls());
            const row = i >= 0 ? rows()[i] : Audio.ready ? volumeRow : null;
            if (!row)
                return;
            row.edit();
        } else if (event.key === Qt.Key_M) {
            const i = RowFocus.focused(controls());
            const row = i >= 0 ? rows()[i] : Audio.ready ? volumeRow : null;
            if (!row || !row.toggles)
                return;
            row.toggled();
        } else {
            return;
        }
        event.accepted = true;
    }

    // The volume's value selected for typing
    function editVolume(): void {
        volumeRow.edit();
    }

    // The outputs as Menu entries (kind icon, name, a Bluetooth output's
    // battery as detail), `current` checked; `node` is the output
    function outputEntries(current: var): var {
        return Sinks.shown(Audio.sinks, Settings.values.sound.hide, current).map(n => {
            const b = Audio.sinkBattery(n);
            return {
                text: Sinks.name(n),
                icon: kindIcons[Sinks.kind(n)],
                detail: b >= 0 ? Format.percent(b) : "",
                checkState: n === current ? Qt.Checked : Qt.Unchecked,
                node: n
            };
        });
    }

    // The outputs' Menu under the chip; a pick makes one the default
    function openOutputs(): void {
        if (!Audio.ready)
            return;
        IslandState.openMenu({
            anchorItem: chip,
            entries: outputEntries(Audio.sink),
            onPick: e => Audio.setDefaultSink(e.node)
        });
    }

    // Play on of `app` as a Menu at its row, `x` px into it (where the
    // right click was; the row's start without one); a pick moves the app
    // to that output
    function openPlayOn(app: string, x: var): void {
        const i = Audio.apps.indexOf(app);
        if (i < 0 || !Audio.canMove)
            return;
        appList.reveal(i, false);
        const row = appList.itemAtIndex(i);
        if (!row)
            return;
        // An app delegate's anchor (itemAtIndex is typed Item)
        // qmllint disable missing-property
        row.anchor.x = Math.max(0, Math.min(row.width, x ?? 0));
        IslandState.openMenu({
            anchorItem: row.anchor,
            entries: [
                {
                    text: "Play on",
                    isTitle: true
                }
            ].concat(outputEntries(Audio.appOutput(app))),
            onPick: e => Audio.playOn(app, e.node)
        });
        // qmllint enable missing-property
    }

    // The rows with a slider above the apps: the volume (while there is an
    // output), the microphone (while it shows)
    function fixedRows(): var {
        return (Audio.ready ? [volumeRow] : []).concat(root.showMic ? [micRow] : []);
    }

    // The rows with a slider, top down: fixedRows, then the apps; null for
    // an app's row the list hasn't made
    function rows(): var {
        const list = fixedRows();
        for (let i = 0; i < appList.count; i++) {
            const item = appList.itemAtIndex(i);
            // An app delegate's row (itemAtIndex is typed Item)
            // qmllint disable missing-property
            list.push(item ? item.row : null);
            // qmllint enable missing-property
        }
        return list;
    }

    // Their sliders, the stops of RowFocus
    function controls(): var {
        return rows().map(r => r ? r.control : null);
    }

    // Gives row i's slider the keyboard focus, an app's row brought into
    // view first (which makes it) with Theme.scrollAhead rows past it;
    // false when there is no such row
    function focusAt(i: int): bool {
        const appsFrom = fixedRows().length;
        if (i >= appsFrom)
            appList.reveal(i - appsFrom, true);
        const row = rows()[i] ?? null;
        if (!row)
            return false;
        row.control.forceActiveFocus();
        return true;
    }

    // The focus `delta` rows down (up); from none to the first
    function moveFocus(delta: int): void {
        const count = rows().length;
        if (count > 0)
            focusAt(RowFocus.next(RowFocus.focused(controls()), delta, count));
    }

    // The panel's main control: the volume and the output's chip
    header: ColumnLayout {
        spacing: Theme.panelGap

        LevelRow {
            id: volumeRow

            enabled: Audio.ready
            // The volume peek's icons; a click toggles mute
            icon: Audio.muted ? Icons.volumeX : Icons.volume2
            toggles: Audio.ready
            toggleName: Audio.muted ? "Unmute" : "Mute"
            value: Audio.volume
            to: Audio.max
            tick: true
            step: Audio.step
            // Grey without an output
            muted: Audio.muted || !Audio.ready
            typing: true
            onMoved: value => Audio.setVolume(value)
            onTyped: value => Audio.setVolume(value)
            onToggled: Audio.toggleMute()

            Binding on valueText {
                when: !Audio.ready
                value: "—"
            }
        }

        Chip {
            id: chip

            objectName: "outputs"
            Layout.leftMargin: Theme.rowPadding
            // A long name elides (and scrolls under the pointer) at the
            // row's inset
            Layout.maximumWidth: parent.width - 2 * Theme.rowPadding
            visible: Audio.ready
            icon: Audio.ready ? root.kindIcons[Sinks.kind(Audio.sink)] : ""
            text: Audio.ready ? Sinks.name(Audio.sink) : ""
            detail: root.battery >= 0 ? Format.percent(root.battery) : ""
            chevron: true
            menuOpen: root.outputsOpen
            onOpened: root.openOutputs()
        }
    }

    Divider {
        visible: root.showMic || root.showApps
    }

    // The microphone while an app records (Audio.micShown), once the
    // default input is bound
    Section {
        id: micSection

        visible: root.showMic
        title: "Microphone"

        LevelRow {
            id: micRow

            icon: Audio.micMuted ? Icons.micOff : Icons.mic
            toggles: true
            toggleName: Audio.micMuted ? "Unmute" : "Mute"
            value: Audio.micVolume
            step: Audio.step
            muted: Audio.micMuted
            typing: true
            onMoved: value => Audio.setMicVolume(value)
            onTyped: value => Audio.setMicVolume(value)
            onToggled: Audio.setMicMuted(!Audio.micMuted)
        }
    }

    Divider {
        visible: root.showMic && root.showApps
    }

    Section {
        visible: root.showApps
        title: "Apps"
    }

    // Never folded under its rows: past the panel's maximum it unfolds and
    // the body is the one scroll (design "General rules" L)
    ListBox {
        id: appList

        // The flickable its rows scroll in: its own, or unfolded the body's
        readonly property Flickable scroll: unfolded ? root.bodyScroll.flick : appList

        objectName: "apps"
        visible: root.showApps
        values: Audio.apps
        minRows: values.length

        delegate: Item {
            id: app

            required property string modelData
            readonly property LevelRow row: appRow
            // Where Play on opens (openPlayOn moves it to the click)
            readonly property Item anchor: playOnAnchor
            // Its middle is in view of the scroll it is in (its icons hide
            // past that edge: the software renderer draws them past a clip)
            readonly property bool middleIn: {
                const f = appList.scroll;
                // Read for their changes (the row moving, the scroll's size):
                // mapToItem() alone follows none
                void [y, f.contentHeight];
                const middle = mapToItem(f.contentItem, 0, height / 2).y;
                return middle >= f.contentY && middle <= f.contentY + f.height;
            }

            width: appList.width
            implicitHeight: Theme.rowHeight
            height: implicitHeight

            // A removed row's slider had the focus: the view takes it back.
            // Its Play on closes.
            ListView.onRemove: {
                if (appRow.control.activeFocus)
                    root.forceActiveFocus();
                if (IslandState.menuSpec?.anchorItem === playOnAnchor)
                    IslandState.closeMenu();
            }

            Item {
                id: playOnAnchor

                height: parent.height
            }

            // Opens the app's Play on where the click was
            TapHandler {
                acceptedButtons: Qt.RightButton
                enabled: Audio.canMove
                onTapped: eventPoint => root.openPlayOn(app.modelData, eventPoint.position.x)
            }

            LevelRow {
                id: appRow

                anchors.verticalCenter: parent.verticalCenter
                x: Theme.rowPadding
                width: parent.width - 2 * Theme.rowPadding
                form: "list"
                title: app.modelData
                picture: Audio.appIcon(app.modelData)
                glyph: Icons.music
                icon: muted ? Icons.volumeX : Icons.volume2
                toggles: true
                toggleName: muted ? "Unmute" : "Mute"
                iconsShown: app.middleIn
                value: Audio.appVolume(app.modelData)
                to: Audio.max
                tick: true
                step: Audio.step
                muted: Audio.appMuted(app.modelData)
                typing: true
                onMoved: value => Audio.setAppVolume(app.modelData, value)
                onTyped: value => Audio.setAppVolume(app.modelData, value)
                onToggled: Audio.setAppMuted(app.modelData, !appRow.muted)
            }
        }
    }

    EmptyState {
        visible: !Audio.ready
        text: "No output"
        reason: "PipeWire isn't ready, or nothing is plugged in"
    }
}

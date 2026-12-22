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

// Sound panel. Header: the default output's volume (LevelRow, icon toggles mute, slider up to
// sound.max with a mark at 100 %) and the output chip, which opens the outputs Menu (a pick sets
// the default). Body: the microphone while an app records (sound.mic) and the playing apps, each a
// LevelRow in a ListBox; a right click on an app opens "Play on" (with pw-metadata and more than
// one output). The app list takes the room the panel leaves it, then scrolls.
//
// Keys: Up/Down move focus between sliders, Left/Right change the focused one (none: the volume),
// m mutes it, Enter types its value. Wheel and arrows step by sound.step.
PanelView {
    id: root

    dockLive: ({
            icon: Audio.muted ? "volume-x" : "volume-2"
        })

    readonly property bool showApps: Audio.apps.length > 0
    readonly property bool showMic: Audio.micShown && Audio.micReady
    readonly property var kindIcons: ({
            headphones: "headphones",
            display: "monitor",
            speaker: "speaker"
        })
    readonly property real battery: Audio.ready ? Audio.sinkBattery(Audio.sink) : -1
    readonly property bool outputsOpen: IslandState.menuSpec?.anchorItem === chip

    // For the key help; the Keys handler below implements them
    keys: [
        {
            keys: "↑ ↓",
            text: "Move between the sliders"
        },
        {
            keys: "← →",
            text: "Change the slider by sound.step (none focused: the volume)"
        },
        {
            keys: "m",
            text: "Mute or unmute it"
        },
        {
            keys: "Enter",
            text: "Type its value"
        }
    ]
    helpQuestion: true
    helpClosesOnly: true
    // Divider, Section and LevelRow have their own gaps
    spacing: 0

    // Outputs and app streams are bound only while this view is open
    Binding {
        target: Audio
        property: "viewing"
        value: root.active
    }

    onActiveChanged: {
        if (active) {
            hideHelp();
            forceActiveFocus();
        }
    }

    Keys.onPressed: event => {
        if (helpKey(event, true)) {
            event.accepted = true;
            return;
        }
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return;
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            moveFocus(event.key === Qt.Key_Down ? 1 : -1);
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
            // A focused slider handles these itself; none is, so they go to the volume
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

    function editVolume(): void {
        volumeRow.edit();
    }

    // Outputs as Menu entries (`node`: the output), `current` checked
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

    function openOutputs(): void {
        if (!Audio.ready)
            return;
        IslandState.openMenu({
            anchorItem: chip,
            entries: outputEntries(Audio.sink),
            onPick: e => Audio.setDefaultSink(e.node)
        });
    }

    // "Play on" Menu for `app` at its row, `x` px in (the click; the row's start without one)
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

    // Slider rows above the apps: the volume (with an output), the mic (while shown)
    function fixedRows(): var {
        return (Audio.ready ? [volumeRow] : []).concat(root.showMic ? [micRow] : []);
    }

    // Slider rows top down: fixedRows, then the apps (null for one the list hasn't created)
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

    // Their sliders, for RowFocus
    function controls(): var {
        return rows().map(r => r ? r.control : null);
    }

    // Focuses row i's slider, revealing an app row first (which creates it) with
    // Theme.scrollAhead rows past it; false when there is no such row
    function focusAt(i: int): bool {
        const appsFrom = fixedRows().length;
        if (i >= appsFrom)
            appList.reveal(i - appsFrom, true);
        const row = rows()[i] ?? null;
        if (!row)
            return false;
        row.control.forceActiveFocus(Qt.TabFocusReason);
        return true;
    }

    function moveFocus(delta: int): void {
        const count = rows().length;
        if (count > 0)
            focusAt(RowFocus.next(RowFocus.focused(controls()), delta, count));
    }

    header: ColumnLayout {
        spacing: Theme.panelGap

        LevelRow {
            id: volumeRow

            enabled: Audio.ready
            icon: Audio.muted ? "volume-x" : "volume-2"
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
            // A long name elides (and scrolls under the pointer) at the row inset
            Layout.maximumWidth: parent.width - 2 * Theme.rowPadding
            visible: Audio.ready
            icon.name: Audio.ready ? root.kindIcons[Sinks.kind(Audio.sink)] : ""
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

    Section {
        id: micSection

        visible: root.showMic
        title: "Microphone"

        LevelRow {
            id: micRow

            icon: Audio.micMuted ? "mic-off" : "mic"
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

    ListBox {
        id: appList

        objectName: "apps"
        visible: root.showApps
        values: Audio.apps

        delegate: Item {
            id: app

            required property string modelData
            readonly property LevelRow row: appRow
            // Play on anchor (openPlayOn moves it to the click)
            readonly property Item anchor: playOnAnchor
            // Row middle within the list's view and the body's; icons hide past that (the software
            // renderer draws them past a clip)
            readonly property bool middleIn: {
                const b = root.bodyScroll.flick;
                // Dependencies: mapToItem() alone tracks no changes
                void [y, appList.contentY, appList.y, b.contentY, b.contentHeight];
                return middleWithin(appList) && middleWithin(b);
            }

            function middleWithin(f: Flickable): bool {
                const middle = mapToItem(f.contentItem, 0, height / 2).y;
                return middle >= f.contentY && middle <= f.contentY + f.height;
            }

            width: appList.width
            implicitHeight: Theme.rowHeight
            height: implicitHeight

            // Takes back the focus from a removed row's slider, closes its Play on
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
                glyph: "music"
                icon: muted ? "volume-x" : "volume-2"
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

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// Power panel: with a battery a PanelHeader (level, UPower estimate, red below battery.low), the
// profile switcher (with power-profiles-daemon), and a tile per power.actions entry. Awake toggles
// Idle.keepAwake and keeps the panel open; other tiles close the island and run. Actions with
// `asks` follow power.confirm: "hold" runs after Theme.holdTime held (pointer or Enter; releasing
// or leaving cancels), "twice" arms for Theme.confirmTimeout and runs on the second use, "off" runs
// at once. A second simultaneous hold, an arrow key, the key help, closing, or a change of
// power.confirm or power.actions ends a hold or an Again. Key repeats count for nothing.
//
// Keys (see `keys`): Left/Right move between tiles, Up to the switcher, Down back; Enter uses the
// focused tile; L locks; 1 2 3 pick a profile. Nothing is focused on opening.
PanelView {
    id: root

    readonly property var profiles: [
        {
            value: PowerProfile.PowerSaver,
            label: "Saver",
            icon: "leaf"
        },
        {
            value: PowerProfile.Balanced,
            label: "Balanced",
            icon: "scale"
        },
        {
            value: PowerProfile.Performance,
            label: "Performance",
            icon: "gauge"
        }
    ].filter(p => p.value !== PowerProfile.Performance || Power.hasPerformance)
    readonly property var icons: ({
            awake: "coffee",
            lock: "lock",
            sleep: "moon",
            restart: "rotate-ccw",
            shutdown: "power",
            logout: "log-out"
        })
    // "about 3 h 10 min left", "charging · full in about 40 min", "on AC" without an estimate;
    // "plug in the charger" appended when low
    readonly property string batteryDetail: Battery.charging ? (Battery.timeToFull > 0 ? "charging · full in about " + Format.duration(Battery.timeToFull) : "on AC") : [Battery.timeToEmpty > 0 ? "about " + Format.duration(Battery.timeToEmpty) + " left" : "", Battery.batteryLow ? "plug in the charger" : ""].filter(t => t !== "").join(" · ")

    // "hold", "twice" or "off"
    readonly property string confirm: Settings.values.power.confirm
    // Held tile id or "", held by "pointer" or "key", progress 0 to 1
    property string holdId: ""
    property string holdBy: ""
    property real holdProgress: 0
    // Tile armed by a first use ("twice"), or ""
    property string armedId: ""
    // Tile Down returns to from the switcher
    property int lastTile: 0
    // For the key help; press() and release() implement them
    keys: {
        const tiles = Power.actions.length > 0;
        const asking = Power.actions.filter(a => a.asks).map(a => a.label).join(", ");
        const rows = [];
        if (tiles)
            rows.push({
                keys: "← →",
                text: "Move between the actions"
            });
        if (tiles && Power.profilesAvailable)
            rows.push({
                keys: "↑ ↓",
                text: "To the profiles and back"
            });
        if (tiles)
            rows.push({
                keys: "Enter",
                text: asking === "" || confirm === "off" ? "Run it" : (confirm === "hold" ? "Run it; held for " : "Run it; twice for ") + asking
            });
        rows.push({
            keys: "L",
            text: "Lock at once"
        });
        if (Power.profilesAvailable)
            rows.push({
                keys: profiles.map((p, i) => String(i + 1)).join(" "),
                text: "Pick a profile"
            });
        return rows;
    }
    helpQuestion: true

    // Recreated tiles may never report their release
    onConfirmChanged: reset()
    Connections {
        target: Power

        function onActionsChanged(): void {
            root.reset();
        }
    }

    onActiveChanged: {
        reset();
        if (active)
            opened();
    }
    // Created while already active (the gallery recreates its views)
    Component.onCompleted: {
        if (active)
            opened();
    }

    function opened(): void {
        hideHelp();
        lastTile = 0;
        dropFocus();
    }

    function dropFocus(): void {
        for (const t of tileItems())
            t.focus = false;
        switcher.focus = false;
        root.forceActiveFocus();
    }

    function reset(): void {
        cancelHold();
        disarm();
    }

    function tileItems(): var {
        const out = [];
        for (let i = 0; i < tileRepeater.count; i++)
            out.push(tileRepeater.itemAt(i));
        return out.filter(t => t !== null);
    }

    // Focus the tile `delta` from the focused one (from none: the first)
    function moveFocus(delta: int): void {
        const list = tileItems();
        if (list.length === 0)
            return;
        lastTile = RowFocus.next(RowFocus.focused(list), delta, list.length);
        list[lastTile].forceActiveFocus(Qt.TabFocusReason);
    }

    function holds(action: var): bool {
        return action.asks && confirm === "hold";
    }

    // A second hold while one runs ends both
    function startHold(id: string, by: string): void {
        if (holdId !== "") {
            cancelHold();
            return;
        }
        disarm();
        holdId = id;
        holdBy = by;
        holdAnimation.restart();
    }

    function cancelHold(): void {
        holdAnimation.stop();
        holdId = "";
        holdBy = "";
        holdProgress = 0;
    }

    function arm(id: string): void {
        armedId = id;
        disarmTimer.restart();
    }

    function disarm(): void {
        disarmTimer.stop();
        armedId = "";
    }

    // A click, or Enter without a hold: Awake toggles, "twice" arms first, a "hold" action waits
    // for its hold, the rest run
    function use(action: var): void {
        if (holds(action))
            return;
        if (action.asks && confirm === "twice" && armedId !== action.id) {
            arm(action.id);
            return;
        }
        disarm();
        if (action.id === "awake")
            Idle.keepAwake = !Idle.keepAwake;
        else
            run(action.id);
    }

    // Close first so focus returns before the lock (niri refuses focus moves while locked)
    function run(id: string): void {
        reset();
        IslandState.close();
        Power.run(id);
    }

    // With the key help open any key only closes it; unhandled keys go on to the island
    function press(event: var): bool {
        const helpWasOpen = helpShown;
        if (helpKey(event, true) || helpWasOpen) {
            if (helpShown) {
                reset();
                dropFocus();
            }
            return true;
        }
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return false;
        const list = tileItems();
        const arrow = [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(event.key);
        if (arrow)
            reset();
        switch (event.key) {
        case Qt.Key_Left:
        case Qt.Key_Right:
            moveFocus(event.key === Qt.Key_Left ? -1 : 1);
            return true;
        case Qt.Key_Up:
            if (switcher.visible)
                switcher.forceActiveFocus(Qt.TabFocusReason);
            return true;
        case Qt.Key_Down:
            if (RowFocus.focused(list) < 0 && list.length > 0) {
                lastTile = Math.min(lastTile, list.length - 1);
                list[lastTile].forceActiveFocus(Qt.TabFocusReason);
            }
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            {
                const t = list[RowFocus.focused(list)];
                if (event.isAutoRepeat || t === undefined)
                    return true;
                if (holds(t.modelData))
                    startHold(t.modelData.id, "key");
                else
                    use(t.modelData);
                return true;
            }
        case Qt.Key_L:
            if (!event.isAutoRepeat)
                run("lock");
            return true;
        case Qt.Key_1:
        case Qt.Key_2:
        case Qt.Key_3:
            {
                if (!Power.profilesAvailable)
                    return false;
                const p = profiles[event.key - Qt.Key_1];
                if (p !== undefined)
                    Power.setProfile(p.value);
                return true;
            }
        }
        return false;
    }

    // Releasing Enter ends its hold
    function release(event: var): bool {
        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter || event.isAutoRepeat || holdBy !== "key")
            return false;
        cancelHold();
        return true;
    }

    // A safety catch: same duration under every island.motion and island.speed
    NumberAnimation {
        id: holdAnimation

        target: root
        property: "holdProgress"
        from: 0
        to: 1
        duration: Theme.holdTime
        onFinished: {
            if (root.holdId !== "")
                root.run(root.holdId);
        }
    }

    Timer {
        id: disarmTimer

        interval: Theme.confirmTimeout
        onTriggered: root.armedId = ""
    }

    // Also receives the keys the tiles and the switcher pass up
    Keys.onPressed: event => {
        event.accepted = root.press(event);
    }
    Keys.onReleased: event => {
        event.accepted = root.release(event);
    }

    header: PanelHeader {
        visible: Battery.present
        glyph: Battery.charging ? "battery-charging" : "battery"
        glyphColor: Battery.charging ? Theme.good : Theme.inkDim
        title: Format.percent(Battery.batteryLevel)
        status: root.batteryDetail
        statusTone: Battery.batteryLow ? "bad" : ""
    }

    FocusScope {
        Layout.fillWidth: true
        implicitHeight: content.implicitHeight

        ColumnLayout {
            id: content

            width: parent.width
            spacing: Theme.panelGap

            // The panel stays open: the raised segment confirms the switch
            Segmented {
                id: switcher

                Layout.fillWidth: true
                visible: Power.profilesAvailable
                stretch: true
                model: root.profiles
                current: root.profiles.findIndex(p => p.value === Power.profile)
                onPicked: index => Power.setProfile(root.profiles[index].value)
            }

            RowLayout {
                Layout.fillWidth: true
                visible: Power.actions.length > 0
                spacing: Theme.gap

                Repeater {
                    id: tileRepeater

                    model: Power.actions

                    Tile {
                        id: tile

                        required property var modelData
                        readonly property bool awake: modelData.id === "awake"

                        holding: root.holdId === modelData.id
                        progress: holding ? root.holdProgress : 0
                        armed: root.armedId === modelData.id
                        text: holding ? "Hold" : armed ? "Again" : modelData.label
                        icon.name: root.icons[modelData.id] ?? "power"
                        toggles: awake
                        lit: awake && Idle.keepAwake
                        onClicked: root.use(tile.modelData)
                        // Releasing or leaving the tile before the hold ran cancels it
                        onPressedChanged: {
                            if (tile.pressed && root.holds(tile.modelData))
                                root.startHold(tile.modelData.id, "pointer");
                            else if (!tile.pressed && root.holdBy === "pointer" && root.holdId === tile.modelData.id)
                                root.cancelHold();
                        }

                        CaptionSource {
                            hovered: tile.awake && tile.hovered
                            icon: "coffee"
                            name: "Keep awake"
                            detail: Idle.keepAwake ? "on" : "off"
                        }
                    }
                }
            }
        }
    }
}

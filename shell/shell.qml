//@ pragma UseQApplication
//@ pragma StateDir $BASE/myelin

// Bound: Variants delegates take modelData as a required property and reach outer ids only qualified
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

import qs.modulelist
import qs.island
import qs.island.surfaces
import qs.lock
import qs.registry
import qs.services
import qs.settings
import qs.theme

ShellRoot {
    id: root

    // Stays the first child: a hot reload matches children by position, and the lock is kept only when
    // LockScreen meets its old self.
    LockScreen {
        mainOutput: root.mainScreen ? root.mainScreen.name : ""
    }

    // Settings.values.island.output by output name or model, else the largest monitor
    readonly property ShellScreen mainScreen: {
        const screens = Quickshell.screens;
        const wanted = Settings.values.island.output;
        let best = null;
        for (const s of screens) {
            if (wanted !== "" && (s.name === wanted || s.model.includes(wanted)))
                return s;
            if (!best || s.width * s.height > best.width * best.height)
                best = s;
        }
        return best;
    }

    readonly property var sideScreens: {
        const others = [];
        for (const s of Quickshell.screens) {
            if (s !== mainScreen)
                others.push(s);
        }
        return others;
    }

    // A warning per missing tool at start
    readonly property var toolsFound: Tools.found

    // Created at start, so the low-battery notice runs without the battery part or the power panel
    readonly property bool batteryLow: Battery.batteryLow

    // A window whose output goes away is closed by the compositor and never reopens, even if `screen` is
    // rebound: Variants builds a fresh island for every new main screen object.
    Variants {
        model: root.mainScreen ? [root.mainScreen] : []

        Island {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: root.sideScreens

        SideStrip {
            required property var modelData
            screen: modelData
            output: modelData.name
        }
    }

    // On every monitor from the dim stage until input lifts it. Keeps its place: a hot reload matches
    // children by position.
    IdleDim {
        mainOutput: root.mainScreen ? root.mainScreen.name : ""
        hole: countdown.hole
    }

    // A click on another monitor closes a pinned state too. niri has already focused that monitor by then,
    // so the focus stays there.
    Variants {
        model: root.sideScreens

        ClickCatcher {
            required property var modelData
            screen: modelData
            onClosing: Focus.focusReturn = ""
        }
    }

    // myelin ipc call island toggle; a state opened here is pinned
    IpcHandler {
        target: "island"

        function toggle(): void {
            Focus.toggle();
        }
        // Any mode but peek (only events peek) and states that are off; rest closes
        function open(mode: string): void {
            Focus.open(mode);
        }
        function close(): void {
            IslandState.close();
        }
        function get(): string {
            return IslandState.mode;
        }
        // One line per view, "id<TAB>title<TAB>group<TAB>on|off": the names open takes
        function list(): string {
            return Views.all.map(v => [v.id, v.title, v.group, IslandState.enabled(v.id) ? "on" : "off"].join("\t")).join("\n");
        }
        // A notification stays in the history; the next waiting one may peek
        function dismissPeek(): void {
            if (IslandState.mode === "peek")
                IslandState.closeWith("dismissed");
        }
        // The notch and the side strip at rest; peeks and opened views still show
        function hide(): void {
            IslandState.userHidden = true;
        }
        function show(): void {
            IslandState.userHidden = false;
        }
        function toggleHidden(): void {
            IslandState.userHidden = !IslandState.userHidden;
        }
    }

    // For the fullscreen check and Focus
    Binding {
        target: IslandState
        property: "output"
        value: root.mainScreen ? root.mainScreen.name : ""
    }

    // A layout switch (a key, not the compositor reconnecting): a status peek, with more than one layout
    Connections {
        target: Compositor

        function onLayoutSwitched(): void {
            if (Compositor.layoutCount > 1)
                Peeks.status("layout", {
                    name: Compositor.layoutName
                });
        }
    }

    // myelin ipc call lock lock (as loginctl lock-session). No unlock: only the password (or loginctl
    // unlock-session) unlocks.
    IpcHandler {
        target: "lock"

        function lock(): void {
            Lock.lock();
        }
        function get(): bool {
            return Lock.active;
        }
    }

    // myelin ipc call idle keepAwake: holds every idle stage off (lock, monitors off, dim, suspend) until
    // allowSleep or a restart. The power panel's Awake is the same switch.
    IpcHandler {
        target: "idle"

        function keepAwake(): void {
            Idle.keepAwake = true;
        }
        function allowSleep(): void {
            Idle.keepAwake = false;
        }
        function toggle(): void {
            Idle.keepAwake = !Idle.keepAwake;
        }
        function get(): bool {
            return Idle.keepAwake;
        }
    }

    // Each module's Main.qml while the module is on. New children go after it: a hot reload matches
    // children by position.
    Mains {}

    // At rest after the unlock
    Connections {
        target: Lock

        function onActiveChanged(): void {
            if (Lock.active)
                IslandState.close();
        }
    }

    // While the idle dim is up, the countdown to the lock as a peek
    IdleCountdown {
        id: countdown
    }

    // The island's colours for other apps, while a theme.export.* key is on
    ThemeExport {
        theme: Theme
    }
}

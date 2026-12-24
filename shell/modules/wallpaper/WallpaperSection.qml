pragma ComponentBehavior: Bound

import QtQuick

import qs.ui.controls
import qs.island
import qs.lib
import qs.ui.patterns
import qs.settings
import qs.theme
import qs.ui.widgets

// Wallpaper picker, the Look panel's first section: a strip over wallpaper.folder (selection large, neighbours
// dimmed), a caption and, with perScreen and several outputs, a screen Chip ("All screens" or an output).
// Keys: arrows/wheel by one, PageUp/PageDown by 5, Home/End, Tab between strip and Chip. wallpaper.pick:
// "move" sets after a pause; "preview" shows it on the desktop after the pause, "enter" shows nothing; both
// keep it only on Enter and restore on any other close.
// "All screens" drops the outputs' own picks.
PanelSection {
    id: root

    readonly property var config: Settings.values.wallpaper
    readonly property bool confirms: config.pick !== "move"
    readonly property bool previews: config.pick === "preview"
    readonly property var items: Wallpapers.items
    property int selected: 0
    // Keeps the selection on its image when the folder changes
    property string selectedPath: ""
    // Strip position in frames (the selection, or sliding there)
    property real position: 0
    // Output the picker sets; "": every output
    property string target: ""
    // "move": the set waiting for its pause ({ path, target } or null), and the last set made,
    // which another screen's selection follows while Wallpapers still checks it
    property var pending: null
    property var lastSet: null
    readonly property bool screenControl: config.perScreen && Wallpapers.screens.length > 1
    readonly property var targets: [""].concat(Wallpapers.screens.map(s => s.name))
    readonly property bool screensOpen: IslandState.menuAt(chip)
    // 16:9 when unknown
    function aspectOf(name: string): real {
        return Wallpapers.screens.find(s => s.name === name)?.aspect ?? 16 / 9;
    }
    readonly property real aspect: target === "" ? 16 / 9 : 16 / 9 * aspectOf(target) / aspectOf(IslandState.output)

    objectName: "look.wallpaper"
    pinned: true
    title: "Wallpaper"
    focusTarget: strip
    keys: (screenControl ? [
            {
                keys: "Tab, then Enter",
                text: "The screen: All screens or one monitor"
            }
        ] : []).concat([
        {
            keys: "← → ↑ ↓ · wheel",
            text: confirms ? "Move by one" : screenControl ? "Move by one and set it (All screens: every monitor)" : "Move by one and set it"
        },
        {
            keys: "PgUp · PgDn",
            text: "Move by 5"
        },
        {
            keys: "Home · End",
            text: "First, last"
        },
        {
            keys: "Enter",
            text: confirms ? "Keep it and close" : "Close"
        },
        {
            keys: "click",
            text: confirms ? "Move to an image; on the middle one: keep it" : "Move to an image; on the middle one: close"
        },
        {
            keys: "Esc",
            text: confirms ? "Put back the one before and close" : "Close"
        }
    ])

    function panel(): var {
        for (let p = parent; p !== null; p = p.parent) {
            const v = p as PanelView;
            if (v)
                return v;
        }
        return null;
    }

    function select(i: int): void {
        if (items.length === 0)
            return;
        // A key past an end sets nothing (on "All screens" a set would drop every output's pick)
        const next = Math.max(0, Math.min(items.length - 1, i));
        if (next === selected && items[next].path === selectedPath)
            return;
        selected = next;
        selectedPath = items[selected].path;
        slide.stop();
        slide.to = selected;
        slide.start();
        if (!confirms)
            pending = {
                path: selectedPath,
                target: target
            };
        pause.restart();
    }

    function move(delta: int): void {
        select(selected + delta);
    }

    // Selects `path` (else the first image) without sliding; drops a waiting set of another image
    function jumpTo(path: string): void {
        slide.stop();
        const i = items.findIndex(it => it.path === path);
        selected = Math.max(0, i);
        selectedPath = items.length > 0 ? items[selected].path : "";
        position = selected;
        if (pending !== null && pending.path !== selectedPath)
            pending = null;
    }

    function put(path: string, output: string): void {
        if (config.perScreen && output === "")
            Wallpapers.setAll(path);
        else
            Wallpapers.set(path, output);
        lastSet = {
            path: path,
            target: output
        };
    }

    function flush(): void {
        const p = pending;
        pending = null;
        if (p !== null)
            put(p.path, p.target);
    }

    // The last set from here while Wallpapers still checks it, else the output's pick
    function shownOn(name: string): string {
        const s = lastSet;
        if (s !== null && (s.target === name || config.perScreen && s.target === "") && Wallpapers.probes.some(pr => pr.file === Paths.expand(s.path)))
            return s.path;
        return Wallpapers.pathFor(name);
    }

    function chooseScreen(name: string): void {
        pause.stop();
        flush();
        Wallpapers.stopPreview();
        target = name;
        jumpTo(shownOn(name));
    }

    function screenLabel(name: string): string {
        return name === "" ? "All screens" : Wallpapers.screens.find(s => s.name === name)?.label ?? name;
    }

    function openScreens(): void {
        if (!screenControl)
            return;
        IslandState.openMenu({
            anchorItem: chip,
            entries: targets.map(name => ({
                        text: screenLabel(name),
                        icon: name === "" ? "" : "monitor",
                        checkState: name === target ? Qt.Checked : Qt.Unchecked,
                        name: name
                    })),
            onPick: e => root.chooseScreen(e.name)
        });
    }

    // Enter: keeps the selection when confirming, else flushes a waiting set (never sets without a
    // move: on "All screens" that would drop every output's own pick); then closes
    function pick(): void {
        const it = items[selected];
        if (!it)
            return;
        pause.stop();
        if (confirms) {
            // Hold the preview so the desktop doesn't flash back while the pick is checked
            if (previews)
                Wallpapers.preview(it.path, target);
            put(it.path, target);
        } else {
            flush();
        }
        IslandState.close();
    }

    // Strip to Chip; from the Chip on to the next section, or with Shift back to the strip
    function tab(back: bool): bool {
        if (chip.activeFocus) {
            chip.focus = false;
            strip.forceActiveFocus(Qt.TabFocusReason);
            return back;
        }
        if (back || !screenControl)
            return false;
        chip.forceActiveFocus(Qt.TabFocusReason);
        return true;
    }

    // Unhandled keys (Escape, Ctrl+Tab) go on to the panel and the island
    function press(event: var): bool {
        if (panel()?.helpKey(event))
            return true;
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            if (event.modifiers & Qt.ControlModifier)
                return false;
            return tab(event.key === Qt.Key_Backtab || event.modifiers & Qt.ShiftModifier);
        }
        const back = event.key === Qt.Key_Left || event.key === Qt.Key_Up;
        const fwd = event.key === Qt.Key_Right || event.key === Qt.Key_Down;
        if (back || fwd)
            move(back ? -1 : 1);
        else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)
            move(event.key === Qt.Key_PageUp ? -5 : 5);
        else if (event.key === Qt.Key_Home)
            select(0);
        else if (event.key === Qt.Key_End)
            select(items.length - 1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            pick();
        else
            return false;
        return true;
    }

    function scrolled(event: var): void {
        const step = wheelSteps.step(event);
        if (step !== 0)
            move(step);
    }

    // Starts on "All screens" (openOn "island": the island's output if listed); without the Chip
    // on the island's output
    onOpened: {
        wheelSteps.sum = 0;
        pending = null;
        lastSet = null;
        target = config.perScreen && (!screenControl || config.openOn === "island" && targets.includes(IslandState.output)) ? IslandState.output : "";
        jumpTo(Wallpapers.pathFor(target));
        chip.focus = false;
    }
    onClosed: {
        pause.stop();
        flush();
        Wallpapers.stopPreview();
    }

    onItemsChanged: {
        if (items.length === 0)
            return;
        const i = items.findIndex(it => it.path === selectedPath);
        jumpTo(items[i >= 0 ? i : Math.min(selected, items.length - 1)].path);
    }

    // The set or preview follows the selection after a pause, not every key press
    Timer {
        id: pause

        interval: 150
        onTriggered: {
            if (!root.confirms) {
                root.flush();
                return;
            }
            const it = root.items[root.selected];
            if (root.panelActive && root.previews && it)
                Wallpapers.preview(it.path, root.target);
        }
    }

    // No gap after a step: every notch moves
    WheelSteps {
        id: wheelSteps

        interval: 0
    }

    NumberAnimation {
        id: slide

        target: root
        property: "position"
        duration: Theme.contentMove
        easing.type: Theme.morphEasing
    }

    Strip {
        id: strip

        items: root.items
        selected: root.selected
        position: root.position
        aspect: root.aspect
        room: root.panel()?.innerMaxHeight ?? 0
        Keys.onPressed: event => {
            event.accepted = root.press(event);
        }
        onTapped: index => index === root.selected ? root.pick() : root.select(index)
        onWheeled: event => root.scrolled(event)

        line: Chip {
            id: chip

            objectName: "screens"
            visible: root.screenControl
            icon.name: root.target === "" ? "" : "monitor"
            text: root.screenLabel(root.target)
            chevron: true
            menuOpen: root.screensOpen
            onOpened: root.openScreens()
        }

        empty: [
            EmptyState {
                standsFor: strip.frames
                visible: Wallpapers.dirExists && root.items.length === 0
                text: `No images in ${root.config.folder}`
                reason: "jpg, png, webp, avif or jxl"
            },
            // The folder elided in the middle, so its last component stays
            Missing {
                standsFor: strip.frames
                tool: Wallpapers.dirExists ? null : {
                    cmd: root.config.folder,
                    text: "Folder not found",
                    reason: folderFit.elidedText
                }

                TextMetrics {
                    id: folderFit

                    font: Theme.roleFont("secondary", false)
                    elide: Text.ElideMiddle
                    elideWidth: strip.width
                    text: root.config.folder
                }
            }
        ]
    }
}

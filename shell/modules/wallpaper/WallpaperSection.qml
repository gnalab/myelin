pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// Wallpaper picker, the Look panel's first, pinned section: a strip over wallpaper.folder with the
// selected image large in the middle and dimmed neighbours, a caption ("name", "n / total"), and
// with perScreen and several outputs a screen Chip whose Menu picks "All screens" or an output.
// Frames are 16:9 for the island's output and "All screens"; another output's frame takes its
// aspect relative to that one, shrunk to fit the panel.
//
// Keys (see `keys`): arrows and the wheel move by one, PageUp/PageDown by 5, Home/End; Tab and
// Shift+Tab between strip and Chip. By wallpaper.pick: "move" sets the selection after a pause
// (Enter closes); "preview" shows it on the desktop after the pause and "enter" shows nothing,
// both keep it only on Enter and restore the previous image on any other close. "All screens"
// sets every output and drops their own picks. Thumbnails load only within `near` frames.
PanelSection {
    id: root

    readonly property var config: Settings.values.wallpaper
    // "preview" or "enter": a move only selects, Enter keeps it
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

    // The panel's room inside its padding (none before it is in one) less the caption and the chip
    readonly property real frameRoom: Math.max(0, (panel()?.innerMaxHeight ?? 0) - caption.implicitHeight - column.spacing - 2 * Theme.gapSmall - (screenControl ? chip.implicitHeight + column.spacing : 0))
    // Strip width (the column's, also while it hides) less a sliver of each neighbour
    readonly property real frameMaxWidth: Math.max(0, column.width - 6 * Theme.wallpaperGap)
    // Landscape: the standard height; portrait: as high as a landscape frame is wide
    readonly property real naturalWidth: aspect >= 1 ? Theme.wallpaperFrameWidth * 9 / 16 * aspect : Theme.wallpaperFrameWidth * aspect
    readonly property real frameScale: Math.min(1, frameMaxWidth / naturalWidth, frameRoom * aspect / naturalWidth)
    // All frames decode at twice the middle frame's size, so moving finds them in Qt's cache
    readonly property int frameWidth: Math.round(naturalWidth * frameScale)
    readonly property int frameHeight: Math.min(Math.round(frameWidth / aspect), Math.floor(frameRoom))
    readonly property int sideWidth: Math.round(frameWidth * Theme.wallpaperSideWidth / Theme.wallpaperFrameWidth)
    // Centre distances: middle to neighbour, then between neighbours
    readonly property real firstStep: (frameWidth + sideWidth) / 2 + Theme.wallpaperGap
    readonly property real step: sideWidth + Theme.wallpaperGap
    readonly property int near: 3

    objectName: "look.wallpaper"
    pinned: true
    title: "Wallpaper"
    focusTarget: keyScope
    // For the key help; press() implements them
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

    // Flushes a waiting set, ends the preview, selects what `name` shows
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
            keyScope.forceActiveFocus(Qt.TabFocusReason);
            return back;
        }
        if (back || !screenControl)
            return false;
        chip.forceActiveFocus(Qt.TabFocusReason);
        return true;
    }

    // Unhandled keys (Escape, Ctrl+Tab) go on to the panel and the island
    function press(event: var): bool {
        if (panel()?.helpKey(event, false))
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

    // Centre offset of the frame `t` frames from the middle
    function offsetAt(t: real): real {
        const a = Math.abs(t);
        return Math.sign(t) * (a <= 1 ? a * firstStep : firstStep + (a - 1) * step);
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
    // Any close flushes a waiting set and ends the preview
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

    component Frame: ClippingRectangle {
        id: frame

        required property int index
        readonly property var image: root.items[index] ?? null
        // Frames from the middle (fractional while sliding); `side` 0 middle to 1 neighbour
        readonly property real t: index - root.position
        readonly property real side: Math.min(1, Math.abs(t))
        readonly property bool middle: index === root.selected

        x: (strip.width - width) / 2 + root.offsetAt(t)
        y: (strip.height - height) / 2
        width: root.frameWidth + (root.sideWidth - root.frameWidth) * side
        height: Math.round(width / root.aspect)
        // Past the neighbours a frame fades out (gone at two), so none shows cut at the edges
        visible: Math.abs(t) < 2
        opacity: (1 + (Theme.wallpaperSideOpacity - 1) * side) * Math.min(1, 2 - Math.abs(t))
        radius: Theme.pictureRadius
        color: Theme.hover
        border.width: middle ? Theme.selectedBorder : 1
        border.color: middle ? Theme.accentInk : Theme.fillBorder

        Image {
            anchors.fill: parent
            visible: status === Image.Ready
            source: frame.image && Math.abs(frame.index - root.selected) <= root.near ? Paths.url(frame.image.path) : ""
            sourceSize: Qt.size(2 * root.frameWidth, 2 * root.frameHeight)
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
        }

        TapHandler {
            onTapped: frame.middle ? root.pick() : root.select(frame.index)
        }
    }

    // The section's focusTarget; holds the Chip too
    FocusScope {
        id: keyScope

        Layout.fillWidth: true
        implicitHeight: column.implicitHeight
        Keys.onPressed: event => {
            event.accepted = root.press(event);
        }

        ColumnLayout {
            id: column

            width: parent.width
            spacing: Theme.gapSmall

            Chip {
                id: chip

                objectName: "screens"
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: column.width
                visible: root.screenControl
                icon.name: root.target === "" ? "" : "monitor"
                text: root.screenLabel(root.target)
                chevron: true
                menuOpen: root.screensOpen
                onOpened: root.openScreens()
            }

            Item {
                id: strip

                Layout.fillWidth: true
                Layout.preferredHeight: root.frameHeight + 2 * Theme.gapSmall
                visible: root.items.length > 0
                clip: true

                Repeater {
                    model: root.items.length

                    Frame {}
                }

                WheelHandler {
                    target: null
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => root.scrolled(event)
                }
            }

            RowLayout {
                id: caption

                Layout.fillWidth: true
                Layout.leftMargin: Theme.rowPadding
                Layout.rightMargin: Theme.rowPadding
                visible: root.items.length > 0
                spacing: Theme.gapMedium

                Label {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    fit: "path"
                    text: root.items[root.selected]?.name ?? ""
                }

                Label {
                    role: "secondary"
                    fit: "value"
                    tabular: true
                    text: `${root.selected + 1} / ${root.items.length}`
                }
            }

            EmptyState {
                Layout.preferredHeight: strip.Layout.preferredHeight
                visible: Wallpapers.dirExists && root.items.length === 0
                text: `No images in ${root.config.folder}`
                reason: "jpg, png, webp, avif or jxl"
            }

            // The folder elided in the middle, so its last component stays
            Missing {
                Layout.preferredHeight: strip.Layout.preferredHeight
                tool: Wallpapers.dirExists ? null : {
                    cmd: root.config.folder,
                    text: "Folder not found",
                    reason: folderFit.elidedText
                }

                // EmptyState's secondary line, at its width
                TextMetrics {
                    id: folderFit

                    font.family: Theme.font
                    font.pixelSize: Theme.smallFontSize
                    elide: Text.ElideMiddle
                    elideWidth: column.width
                    text: root.config.folder
                }
            }
        }
    }
}

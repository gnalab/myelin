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

// The wallpaper picker, the Look panel's first section (pinned: the panel's
// header, the levels scroll under it). A strip over the images of
// wallpaper.folder, the selected one large in the middle with the accent
// border, its neighbours smaller and dimmed at its sides; under it the
// strip's caption line: the file name at the inset (elided in the middle,
// so the extension stays) and "n / total" at the end. With
// wallpaper.perScreen and more than one monitor, a Chip naming the screen
// it is for sits centred over the strip and opens a Menu: "All screens",
// then each monitor (Wallpapers.screens), the current one checked; it
// starts on "All screens" (wallpaper.openOn "island": on the island's
// monitor). Opens on the image the screen shows.
//
// The frames' shape is relative to the island's screen (design Look F): the
// island's own screen (and "All screens") is the standard 16:9 frame
// whatever its aspect; a screen picked takes its aspect relative to that
// one (twice as wide, turned). A landscape frame keeps the standard height
// and grows wider up to the strip less a sliver of each neighbour; a
// portrait one is as high as a landscape frame is wide; smaller still (the
// shape kept) where that doesn't fit the panel's maximum height.
//
// Keys, while the strip has the keyboard (the panel gives it the strip when
// it opens): Left/Right, Up/Down and the wheel move by one, PageUp/PageDown
// by 5, Home/End to the ends, a click on another frame moves there; moving
// stops at the ends and slides the strip. Tab goes from the strip to the
// screen Chip (Enter or Space opens its Menu) and on from there to the
// panel's next section; Shift+Tab from the Chip back to the strip. F1 shows
// the panel's keys; any key closes them.
//
// What a move does, by wallpaper.pick:
// - "move": the selected image is set after a short pause (one set per pause,
//   not per key while a key repeats), on "All screens" for every monitor
//   (their own picks dropped). Enter (or a click on the middle) closes the
//   island; Esc and every other close just close. A set still waiting for
//   its pause is made before the panel closes or the picker goes to another
//   screen.
// - "preview" and "enter": "preview" shows the selected image on the
//   desktop after the pause (on every monitor for "All screens"), "enter"
//   nothing; Enter (or a click on the middle) keeps it and closes ("All
//   screens" sets every monitor and drops their own picks); Esc, and closing
//   without Enter (a click outside, auto-close, another state), puts back
//   the image before. Going to another screen ends the preview.
//
// Thumbnails load only for the frames within `near` of the selection; the
// others are plain tiles until they come near. An empty folder shows an
// EmptyState in the strip's place, a missing one "Folder not found" and the
// folder, given way in the middle (no caption either way).
PanelSection {
    id: root

    readonly property var config: Settings.values.wallpaper
    // wallpaper.pick: confirms, a move only selects and Enter keeps it
    // ("preview", "enter"); previews, the desktop shows the selection
    // meanwhile ("preview")
    readonly property bool confirms: config.pick !== "move"
    readonly property bool previews: config.pick === "preview"
    readonly property var items: Wallpapers.items
    property int selected: 0
    // The selected image's path, so a change in the folder keeps the selection on it
    property string selectedPath: ""
    // Where the strip stands, in frames (the selection, or on its way there)
    property real position: 0
    // The output the picker sets; "": every output ("All screens", or
    // perScreen off)
    property string target: ""
    // With wallpaper.pick "move": the move waiting for its pause, { path,
    // target }, else null; and the last one set while open, which the
    // selection on another screen follows while Wallpapers still checks it
    property var pending: null
    property var lastSet: null
    // The screen Chip: with perScreen and more than one monitor; its
    // targets in order
    readonly property bool screenControl: config.perScreen && Wallpapers.screens.length > 1
    readonly property var targets: [""].concat(Wallpapers.screens.map(s => s.name))
    // The screen's Menu shows (the Chip lit)
    readonly property bool screensOpen: IslandState.menuSpec?.anchorItem === chip
    // Width over height of a screen (16:9 when unknown)
    function aspectOf(name: string): real {
        return Wallpapers.screens.find(s => s.name === name)?.aspect ?? 16 / 9;
    }
    // The frames' shape: 16:9 for the island's screen, a target's relative
    // to it
    readonly property real aspect: target === "" ? 16 / 9 : 16 / 9 * aspectOf(target) / aspectOf(IslandState.output)

    // Height for the middle frame: the panel's most less its padding, the
    // caption, the Chip and the gaps
    readonly property real frameRoom: Theme.panelMaxHeight - 2 * Theme.panelPadding - caption.implicitHeight - column.spacing - 2 * Theme.gapSmall - (screenControl ? chip.implicitHeight + column.spacing : 0)
    // Widest a middle frame may be: the strip (the column's width, also
    // while it hides: the empty states take its height) less a sliver of
    // each neighbour and the gaps to them
    readonly property real frameMaxWidth: Math.max(0, column.width - 6 * Theme.wallpaperGap)
    // The middle frame at its natural size: a landscape one the standard
    // height, a portrait one as high as a landscape one is wide
    readonly property real naturalWidth: aspect >= 1 ? Theme.wallpaperFrameWidth * 9 / 16 * aspect : Theme.wallpaperFrameWidth * aspect
    readonly property real frameScale: Math.min(1, frameMaxWidth / naturalWidth, frameRoom * aspect / naturalWidth)
    // Frame sizes: the middle one and the others (the standard proportion
    // of the middle); one decode size for all, at twice the middle frame's,
    // so moving finds them in Qt's cache
    readonly property int frameWidth: Math.round(naturalWidth * frameScale)
    readonly property int frameHeight: Math.min(Math.round(frameWidth / aspect), Math.floor(frameRoom))
    readonly property int sideWidth: Math.round(frameWidth * Theme.wallpaperSideWidth / Theme.wallpaperFrameWidth)
    // From the middle frame's centre to a neighbour's, and between two
    // neighbours further out
    readonly property real firstStep: (frameWidth + sideWidth) / 2 + Theme.wallpaperGap
    readonly property real step: sideWidth + Theme.wallpaperGap
    // Thumbnails load this many frames either side of the selection
    readonly property int near: 3

    objectName: "look.wallpaper"
    pinned: true
    title: "Wallpaper"
    focusTarget: keyScope
    // The keys and what they do; the key help lists them. Read with press()
    // below, which it describes.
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

    // The panel this section is in (its key help)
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
        // A key past an end changes nothing, so it sets nothing either (on
        // "All screens" a set would drop every monitor's own pick)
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

    // By `delta`, stopping at the ends
    function move(delta: int): void {
        select(selected + delta);
    }

    // The selection on `path` (else the first image), the strip there at
    // once; a waiting set of another image is dropped (one the folder lost)
    function jumpTo(path: string): void {
        slide.stop();
        const i = items.findIndex(it => it.path === path);
        selected = Math.max(0, i);
        selectedPath = items.length > 0 ? items[selected].path : "";
        position = selected;
        if (pending !== null && pending.path !== selectedPath)
            pending = null;
    }

    // Sets `path` for `output`: "All screens" (perScreen, "") sets every
    // monitor and drops their own picks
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

    // Makes the set waiting for its pause now
    function flush(): void {
        const p = pending;
        pending = null;
        if (p !== null)
            put(p.path, p.target);
    }

    // What `name` shows: the last image set from here while Wallpapers is
    // still checking it (its probe waits), else its pick
    function shownOn(name: string): string {
        const s = lastSet;
        if (s !== null && (s.target === name || config.perScreen && s.target === "") && Wallpapers.probes.some(pr => pr.file === Paths.expand(s.path)))
            return s.path;
        return Wallpapers.pathFor(name);
    }

    // The picker for `name` ("": every screen): a waiting set is made for
    // the screen it was for, the preview ends, the selection goes to what
    // the new one shows
    function chooseScreen(name: string): void {
        pause.stop();
        flush();
        Wallpapers.stopPreview();
        target = name;
        jumpTo(shownOn(name));
    }

    // A screen's name in the Chip and the Menu ("": All screens)
    function screenLabel(name: string): string {
        return name === "" ? "All screens" : Wallpapers.screens.find(s => s.name === name)?.label ?? name;
    }

    // The screens' Menu under the Chip: All screens, then each monitor, the
    // current one checked; a pick goes to that screen
    function openScreens(): void {
        if (!screenControl)
            return;
        IslandState.openMenu({
            anchorItem: chip,
            entries: targets.map(name => ({
                        text: screenLabel(name),
                        icon: name === "" ? "" : Icons.monitor,
                        checkState: name === target ? Qt.Checked : Qt.Unchecked,
                        name: name
                    })),
            onPick: e => root.chooseScreen(e.name)
        });
    }

    // Enter: with a move that only selects keeps the selected image, else
    // makes a waiting set (never one without a move: the picker opens on "All
    // screens", and closing it with Enter must not drop every monitor's own
    // pick); then closes
    function pick(): void {
        const it = items[selected];
        if (!it)
            return;
        pause.stop();
        if (confirms) {
            // The held preview becomes the picked image, so the desktop
            // doesn't flash back to the old one while the pick is checked
            // and saved
            if (previews)
                Wallpapers.preview(it.path, target);
            put(it.path, target);
        } else {
            flush();
        }
        IslandState.close();
    }

    // Tab within the section: from the strip to the Chip; from the Chip on
    // (the strip keeps the section's focus, the panel moves to the next
    // section) or, with Shift, back to the strip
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

    // The section's keys; Escape, Ctrl+Tab (the next panel) and anything
    // else go on to the panel and the island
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

    // Up: the previous image, down: the next (WheelSteps)
    function scrolled(event: var): void {
        const step = wheelSteps.step(event);
        if (step !== 0)
            move(step);
    }

    // The centre of a frame `t` frames from the middle, from the strip's
    // centre: the neighbours sit next to the middle frame, the others a
    // neighbour's width apart
    function offsetAt(t: real): real {
        const a = Math.abs(t);
        return Math.sign(t) * (a <= 1 ? a * firstStep : firstStep + (a - 1) * step);
    }

    // Opened: with the Chip "All screens" (openOn "island": the island's
    // screen, "All screens" when the Chip doesn't list it); without it the
    // island's screen. The strip (focusTarget) takes the keyboard when the
    // panel opens on this section (PanelSection.takeKeys).
    onOpened: {
        wheelSteps.sum = 0;
        pending = null;
        lastSet = null;
        target = config.perScreen && (!screenControl || config.openOn === "island" && targets.includes(IslandState.output)) ? IslandState.output : "";
        jumpTo(Wallpapers.pathFor(target));
        chip.focus = false;
    }
    // Every way the panel closes makes a waiting set and ends a preview:
    // Esc, Enter (the pick shows once it loaded), a click outside, the
    // auto-close, another state
    onClosed: {
        pause.stop();
        flush();
        Wallpapers.stopPreview();
    }

    // Files added or removed: the selection stays on its image if it is still there
    onItemsChanged: {
        if (items.length === 0)
            return;
        const i = items.findIndex(it => it.path === selectedPath);
        jumpTo(items[i >= 0 ? i : Math.min(selected, items.length - 1)].path);
    }

    // The set (wallpaper.pick "preview": the preview) follows the selection
    // after a pause, not every key press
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
        // Frames from the middle (fractional while the strip slides), and
        // how far it is from being the middle one (0) to a neighbour (1)
        readonly property real t: index - root.position
        readonly property real side: Math.min(1, Math.abs(t))
        // Past the neighbours a frame fades out (gone two frames away), so
        // none shows cut at the strip's edges
        readonly property bool middle: index === root.selected

        x: (strip.width - width) / 2 + root.offsetAt(t)
        y: (strip.height - height) / 2
        width: root.frameWidth + (root.sideWidth - root.frameWidth) * side
        height: Math.round(width / root.aspect)
        visible: Math.abs(t) < 2
        opacity: (1 + (Theme.wallpaperSideOpacity - 1) * side) * Math.min(1, 2 - Math.abs(t))
        radius: Theme.pictureRadius
        color: Theme.hover
        border.width: middle ? Theme.selectedBorder : 1
        border.color: middle ? Theme.accentInk : Theme.fillBorder

        Image {
            anchors.fill: parent
            visible: status === Image.Ready
            // Only near the selection: a plain tile until it comes near
            source: frame.image && Math.abs(frame.index - root.selected) <= root.near ? Wallpapers.url(frame.image.path) : ""
            sourceSize: Qt.size(2 * root.frameWidth, 2 * root.frameHeight)
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
        }

        TapHandler {
            onTapped: frame.middle ? root.pick() : root.select(frame.index)
        }
    }

    // The strip's keys (the section's focusTarget); the Chip inside it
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
                icon: root.target === "" ? "" : Icons.monitor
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

            // The strip's caption: what's picked at the inset, the count at
            // the end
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

            // An empty folder, in the strip's place
            EmptyState {
                Layout.preferredHeight: strip.Layout.preferredHeight
                visible: Wallpapers.dirExists && root.items.length === 0
                text: `No images in ${root.config.folder}`
                reason: "jpg, png, webp, avif or jxl"
            }

            // A missing folder, in the strip's place: the folder given way
            // in the middle, so its last folder stays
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

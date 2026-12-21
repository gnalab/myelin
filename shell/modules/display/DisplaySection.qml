pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme

import "Outputs.js" as Outputs

// The displays' brightness in the Look panel, under "Display" (one) or
// "Displays" (several). Screens are peers (design Look A): one alone is
// the only level of its kind, the main form with the sun and no name;
// several are each a list row (the monitor glyph, the name, the link
// button, the bar, the value), the island's screen first only in the
// order, then the others in the order of the outputs, displays on no known
// output after them. The island's screen is named by its label, every
// other by its label and its output ("Built-in · eDP-1").
//
// Linking is per screen, in the row's one toggle slot: the link button,
// lit while that screen is linked (Brightness.setLinked). Moving a linked
// screen's bar moves every linked screen by as much, each keeping its own
// value; an unlinked screen moves alone (Brightness.lead). A value takes
// typing, the same way. A DDC monitor's value reads "…" until it took the
// change (Brightness writes it once the bar stops). A display plugged in or
// out fades its row in or out, the rows after it move.
//
// Absent without a display, unless nothing else is in the panel (the
// wallpaper module off, no keyboard light): then "No adjustable displays"
// and why.
PanelSection {
    id: root

    readonly property var displays: Brightness.displays
    readonly property bool many: displays.length > 1
    // Nothing to adjust and nothing else in the panel
    readonly property bool none: displays.length === 0 && Brightness.keyboard === null && !Settings.moduleOn("wallpaper")
    // The island's display first, then the rest in the order of the
    // outputs; displays on no known output after them, in Brightness' order
    readonly property var ordered: {
        const names = root.outputNames(Quickshell.screens);
        const rank = d => {
            if (Outputs.onOutput(d, IslandState.output))
                return -1;
            const i = names.indexOf(d.output);
            return i < 0 ? names.length : i;
        };
        return displays.map((d, i) => ({
                    d: d,
                    i: i
                })).sort((a, b) => rank(a.d) - rank(b.d) || a.i - b.i).map(k => k.d);
    }
    // A bar's step for the wheel and the keys
    readonly property real step: Settings.values.display.step / 100

    objectName: "look.display"
    present: displays.length > 0 || none
    title: many ? "Displays" : "Display"
    focusTarget: levelKeys
    keys: displays.length === 0 ? [] : (many ? [
                {
                    keys: "↑ ↓",
                    text: "The previous or next level"
                }
            ] : []).concat([
        {
            keys: "← → · wheel",
            text: "Step the focused level"
        },
        {
            keys: "Enter",
            text: "Type its value"
        }
    ])

    // The panel opened on this section: the keys, no level focused; a
    // brightness peek's display's row (`from.output`) first, else the first
    function takeKeys(from: var): void {
        const at = from === null ? -1 : root.ordered.findIndex(d => Outputs.onOutput(d, from.output ?? ""));
        levelKeys.take(at < 0 ? null : list.itemAtIndex(at)?.row ?? null);
    }

    // Enter on the levels: the focused level's value (else the first's)
    // for typing
    function editLevel(): void {
        levelKeys.edit();
    }

    // A display's value: "…" while a monitor hasn't taken it yet
    function valueOf(level: real, waiting: bool): string {
        return waiting ? "…" : Format.percent(level);
    }

    // Takes var: Quickshell.screens is a typed list
    function outputNames(screens: var): var {
        return Array.from(screens).map(s => s.name);
    }

    // A display's name: the island's screen its label; another its label
    // and, when known and other, its output
    function nameOf(d: var): string {
        return Outputs.onOutput(d, IslandState.output) ? d.label : Outputs.nameOf(d, " · ", "");
    }

    // The IconButton under `item` (its children, depth first), else null
    function buttonIn(item: Item): IconButton {
        for (const c of item.children) {
            const found = (c as IconButton) ?? buttonIn(c);
            if (found !== null)
                return found;
        }
        return null;
    }

    // DDC monitors are read again while the panel is open (they aren't polled)
    Binding {
        target: Brightness
        property: "viewing"
        value: root.panelActive
    }

    LevelKeys {
        id: levelKeys

        implicitHeight: column.implicitHeight
        rows: () => Array.from({
                length: list.count
            }, (_, i) => list.itemAtIndex(i)?.row ?? null)

        ColumnLayout {
            id: column

            width: parent.width
            spacing: 0

            ListView {
                id: list

                // Its rows (delegates), one still fading out included
                property int rows: 0

                Layout.fillWidth: true
                // As tall as its rows, a fading one too (contentHeight
                // drops at once)
                Layout.preferredHeight: Math.max(contentHeight, contentItem.childrenRect.height)
                visible: count > 0 || rows > 0
                interactive: false
                model: ScriptModel {
                    values: root.ordered
                }

                add: Transition {
                    NumberAnimation {
                        property: "opacity"
                        from: 0
                        to: 1
                        duration: Theme.quickDuration
                    }
                }
                remove: Transition {
                    NumberAnimation {
                        property: "opacity"
                        to: 0
                        duration: Theme.quickDuration
                    }
                }
                displaced: Transition {
                    NumberAnimation {
                        property: "y"
                        duration: Theme.rowMove
                        easing.type: Theme.morphEasing
                    }
                }

                delegate: Item {
                    id: entry

                    required property var modelData
                    readonly property LevelRow row: level
                    // What the row shows; a display that went away keeps it
                    // while its row fades out
                    property var shown: ({
                            name: "",
                            level: 0,
                            waiting: false,
                            linked: false
                        })
                    // The link button (LevelRow's toggle)
                    property IconButton link: null

                    width: list.width
                    implicitHeight: box.implicitHeight
                    Component.onCompleted: {
                        list.rows++;
                        link = root.buttonIn(level);
                    }
                    // (the view itself may go first, with the module)
                    Component.onDestruction: if (list)
                        list.rows--

                    Binding {
                        target: entry
                        property: "shown"
                        when: !!entry.modelData
                        value: entry.modelData ? {
                            name: root.nameOf(entry.modelData),
                            level: entry.modelData.level,
                            waiting: entry.modelData.waiting,
                            linked: entry.modelData.linked
                        } : null
                        restoreMode: Binding.RestoreNone
                    }

                    // Lit while the screen is linked (LevelRow's toggle has
                    // no state of its own)
                    Binding {
                        target: entry.link
                        property: "active"
                        value: entry.shown.linked
                        when: entry.link !== null
                    }

                    ColumnLayout {
                        id: box

                        width: parent.width
                        spacing: 0

                        LevelRow {
                            id: level

                            form: root.many ? "list" : "main"
                            glyph: root.many ? Icons.monitor : ""
                            icon: root.many ? Icons.link : Icons.sun
                            toggles: root.many
                            toggleName: "Link"
                            title: root.many ? entry.shown.name : ""
                            step: root.step
                            typing: true
                            value: entry.shown.level
                            valueText: root.valueOf(value, entry.shown.waiting)
                            onMoved: value => Brightness.lead(entry.modelData, value)
                            onTyped: value => Brightness.lead(entry.modelData, value)
                            onToggled: Brightness.setLinked(entry.modelData, !entry.modelData.linked)
                        }
                    }
                }
            }

            EmptyState {
                visible: root.none
                text: "No adjustable displays"
                reason: "Needs a backlight or a DDC/CI monitor"
            }
        }
    }
}

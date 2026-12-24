pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.lib
import qs.ui.patterns
import qs.services
import qs.services.bus
import qs.settings
import qs.theme

import "../theme/export/Targets.js" as Targets

// The theme panel: theme.source, theme.mode, theme.scheme, theme.contrast and, for custom colours,
// theme.accent, one row each (ThemeRow) in a list; then the Export section, its list a row per
// theme.export.* target with the line its app's config takes (ExportRow). A change applies at once (the
// island shows it) and goes to overrides.json. Wallpaper is greyed without a wallpaper image or matugen,
// Custom without matugen; rows whose needs aren't met are greyed with the reason. Keys: Up/Down (Ctrl+J/K)
// select a row, from one list into the other, Left/Right step its value, Enter the next choice, the scheme's
// Menu, typing or the export's switch, Ctrl+C copies an export's line.
SettingsPanel {
    id: root

    // The rows in order; the accent's only for custom colours
    readonly property var all: [
        {
            key: "theme.source"
        },
        {
            key: "theme.mode"
        },
        {
            key: "theme.scheme"
        },
        {
            key: "theme.contrast"
        },
        {
            key: "theme.accent"
        }
    ]
    readonly property var theme: Settings.values.theme
    readonly property var keyRows: all.filter(r => r.key !== "theme.accent" || theme.source === "custom")
    readonly property var exports: Targets.all.map(t => ({
                key: "theme.export." + t.id,
                target: t
            }))
    // Every row, in the order the selection walks: the keys' rows, then the targets
    readonly property var rows: keyRows.concat(exports)
    // Where the export writes
    readonly property string exportDir: Paths.theme
    // Tools.missing's { cmd, text, reason } while matugen is missing (tests set it)
    property var missing: Tools.missing("matugen", "")
    readonly property bool hasWallpaper: Bus.wallpaperPathFor(Matugen.outputName) !== ""
    // Why a source is greyed, or ""
    readonly property string sourceNote: missing !== null ? missing.text : !hasWallpaper ? "Wallpaper needs an image" : ""
    // The Export section's status line
    readonly property string exportNote: missing !== null ? missing.text + ": nothing is exported" : ""
    // GNOME's accents, as the preset swatches
    readonly property var presets: Object.values(Theme.gnomeAccents)
    // The hex field has the keys (set by its row): the panel then stays open off the island
    property bool typing: false

    keys: [
        {
            keys: "↑ ↓ · Ctrl+J/K",
            text: "Move the selection"
        },
        {
            keys: "← →",
            text: "Step the choice, the contrast or the accent"
        },
        {
            keys: "Enter",
            text: "The next choice, the scheme's menu, type, or switch an export"
        },
        {
            keys: "Ctrl+C",
            text: "Copy an export's line"
        }
    ]
    helpQuestion: true
    helpClosesOnly: true

    function choiceText(key: string, v: string): string {
        if (key === "theme.source" && v === "gnome")
            return "GNOME";
        return Settings.titleOf(key === "theme.scheme" ? v.replace(/^scheme-/, "").replace(/-/g, " ") : v);
    }

    // False for a source that can't show its colours now
    function usable(key: string, v: string): bool {
        if (key !== "theme.source" || v === "gnome")
            return true;
        return missing === null && (v === "custom" || hasWallpaper);
    }

    // Key row `index` while its control takes input, else null
    function rowAt(index: int): ThemeRow {
        const item = list.itemAtIndex(index) as ThemeRow;
        return item !== null && !item.waiting ? item : null;
    }

    // Row `index` of rows in view, in the list that holds it; `ahead`: with the rows past it a move key shows
    function revealRow(index: int, ahead: bool): void {
        if (index < keyRows.length)
            list.reveal(index, ahead);
        else
            exportList.reveal(index - keyRows.length, ahead);
    }

    // Whether target `t` is exported
    function exportOn(t: var): bool {
        return theme.export[t.id] === true;
    }

    // The line target `t`'s app takes
    function lineOf(t: var): string {
        return t.line(exportDir + "/" + t.file);
    }

    // Left/Right: the neighbouring choice, a contrast step, the neighbouring preset
    function stepRow(index: int, steps: int): void {
        const item = rowAt(index);
        const key = item?.key ?? "";
        if (key === "theme.source" || key === "theme.mode") {
            item.segments.stepBy(steps);
        } else if (key === "theme.scheme") {
            change(key, Steps.choice(Settings.rules[key].oneOf, theme.scheme, steps));
        } else if (key === "theme.contrast") {
            const rule = Settings.rules[key];
            change(key, Steps.stepped(theme.contrast, steps, Settings.entryOf[key].step, rule.min, rule.max));
        } else if (key === "theme.accent") {
            const at = presets.findIndex(c => c.toLowerCase() === theme.accent.toLowerCase());
            change(key, presets[at < 0 ? (steps > 0 ? 0 : presets.length - 1) : Math.max(0, Math.min(presets.length - 1, at + steps))]);
        }
    }

    // Enter: the next choice (round), the scheme's Menu, the contrast's or the accent's typing, an export on
    // or off
    function activate(index: int): void {
        const target = rows[index]?.target;
        if (target) {
            if (missing === null)
                change(rows[index].key, !exportOn(target));
            return;
        }
        const item = rowAt(index);
        const key = item?.key ?? "";
        if (key === "theme.source" || key === "theme.mode")
            item.segments.stepBy(1, true);
        else if (key === "theme.scheme")
            item.openChoices();
        else
            item?.edit();
    }

    function press(event: var): bool {
        if (helpKey(event))
            return true;
        if (event.modifiers & (Qt.AltModifier | Qt.MetaModifier))
            return false;
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        if (!ctrl && (event.key === Qt.Key_Up || event.key === Qt.Key_Down) || ctrl && (event.key === Qt.Key_J || event.key === Qt.Key_K)) {
            move(event.key === Qt.Key_Down || event.key === Qt.Key_J ? 1 : -1, true);
            return true;
        }
        if (ctrl && event.key === Qt.Key_C && rows[selected]?.target) {
            copyText(lineOf(rows[selected].target));
            return true;
        }
        // While the hex field types, Left/Right past its text step nothing
        if (ctrl || typing)
            return false;
        if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
            stepRow(selected, event.key === Qt.Key_Left ? -1 : 1);
            return true;
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            activate(selected);
            return true;
        }
        return false;
    }

    listBox: list
    count: rows.length
    // The selection is in one of two lists: revealRow() shows it
    revealLater: true
    onSelectedByKeys: index => revealRow(index, true)
    wantsKeyboard: typing
    // The selection stays in the lists
    onCountChanged: selected = Math.min(selected, Math.max(0, count - 1))
    onActiveChanged: {
        if (active) {
            refused = null;
            selected = 0;
            list.positionViewAtBeginning();
            exportList.positionViewAtBeginning();
            forceActiveFocus();
        } else {
            Settings.flush();
        }
    }
    Keys.onPressed: event => {
        event.accepted = root.press(event);
    }

    ListBox {
        id: list

        values: root.keyRows
        lines: 2

        HoverSelect {
            listView: list
            onPicked: index => root.selected = index
        }

        delegate: ThemeRow {
            width: list.width
            view: root
            hoverSelects: true
            selected: index === root.selected
        }
    }

    Section {
        title: "Export"
        status: root.exportNote
        statusTone: "warn"

        ListBox {
            id: exportList

            values: root.exports
            lines: 2

            HoverSelect {
                listView: exportList
                onPicked: index => root.selected = root.keyRows.length + index
            }

            delegate: ExportRow {
                required property var modelData
                required property int index

                width: exportList.width
                target: modelData.target
                view: root
                key: modelData.key
                on: root.exportOn(modelData.target)
                hoverSelects: true
                selected: root.keyRows.length + index === root.selected
            }
        }
    }
}

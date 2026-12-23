pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme

// The theme panel: theme.source, theme.mode, theme.scheme, theme.contrast and, for custom colours,
// theme.accent, one row each (ThemeRow). A change applies at once (the island shows it) and goes to
// overrides.json. Wallpaper is greyed without a wallpaper image or matugen, Custom without matugen; rows
// whose needs aren't met are greyed with the reason. Keys: Up/Down (Ctrl+J/K) select a row, Left/Right step
// its value, Enter the next choice, the scheme's Menu or typing.
ListPanel {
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
    readonly property var rows: all.filter(r => r.key !== "theme.accent" || theme.source === "custom")
    // Tools.missing's { cmd, text, reason } while matugen is missing (tests set it)
    property var missing: Tools.missing("matugen", "")
    readonly property bool hasWallpaper: Bus.wallpaperFor(Matugen.outputName) !== ""
    // Why a source is greyed, or ""
    readonly property string sourceNote: missing !== null ? missing.text : !hasWallpaper ? "Wallpaper needs an image" : ""
    // GNOME's accents, as the preset swatches
    readonly property var presets: Object.values(Theme.gnomeAccents)
    // { key, text }, or null
    property var refused: null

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
            text: "The next choice, the scheme's menu, or type"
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

    // "" or why not (shown on its row)
    function change(key: string, value: var): string {
        const why = Settings.setOverride(key, value);
        refused = why === "" ? null : {
            key: key,
            text: Settings.refusalShown(key, why)
        };
        return why;
    }

    // Row `index` while its control takes input, else null
    function rowAt(index: int): ThemeRow {
        const item = list.itemAtIndex(index) as ThemeRow;
        return item !== null && !item.waiting ? item : null;
    }

    // Left/Right: the neighbouring choice, a contrast step, the neighbouring preset
    function stepRow(index: int, steps: int): void {
        const item = rowAt(index);
        const key = item?.key ?? "";
        if (key === "theme.source" || key === "theme.mode") {
            item.segments.stepBy(steps);
        } else if (key === "theme.scheme") {
            const all = Settings.rules[key].oneOf;
            change(key, all[Math.max(0, Math.min(all.length - 1, all.indexOf(theme.scheme) + steps))]);
        } else if (key === "theme.contrast") {
            const rule = Settings.rules[key];
            change(key, Steps.stepped(theme.contrast, steps, Settings.entryOf[key].step, rule.min, rule.max));
        } else if (key === "theme.accent") {
            const at = presets.findIndex(c => c.toLowerCase() === theme.accent.toLowerCase());
            change(key, presets[at < 0 ? (steps > 0 ? 0 : presets.length - 1) : Math.max(0, Math.min(presets.length - 1, at + steps))]);
        }
    }

    // Enter: the next choice (round), the scheme's Menu, the contrast's or the accent's typing
    function activate(index: int): void {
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
        if (ctrl)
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
    wantsKeyboard: true
    onCountChanged: selected = Math.min(selected, Math.max(0, count - 1))
    onActiveChanged: {
        if (active) {
            refused = null;
            selected = 0;
            list.positionViewAtBeginning();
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

        values: root.rows
        rowHeight: Theme.rowHeightTall

        HoverSelect {
            listView: list
            onPicked: index => root.selected = index
        }

        delegate: ThemeRow {
            width: list.width
            hoverSelects: true
            view: root
            selected: index === root.selected
        }
    }
}

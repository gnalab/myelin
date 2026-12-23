import qs.controls
import qs.patterns

// tests/view-theme, cut into the gallery shell (`root`, `body`, `screen`, `pointer` are the gallery's).
// Settings is the real one; Matugen the gallery's fixture (a `use` set's scheme). Each scene starts with no
// overrides.
GalleryRunner {
    id: t

    readonly property var keys: ["theme.source", "theme.mode", "theme.scheme", "theme.contrast", "theme.accent"]
    readonly property var targets: ["gtk4", "gtk3", "qt6ct", "niri", "hyprland", "kitty", "foot", "alacritty", "ghostty"]

    prefix: "theme: "
    gallery: root
    body: body
    pointer: pointer

    function panel(): var {
        return body.item.panels.theme;
    }

    // The scene without the last one's overrides (the gallery reloads them only when its own differ)
    function fresh(name: string, more: var): var {
        Settings.resetAll();
        return scene(name, more);
    }

    // The keys' rows shown, in order
    function shown(): var {
        return panel().keyRows.map(r => r.key);
    }

    // The row of a key (a theme.export.* key: its target's), or null
    function row(key: string): var {
        const p = panel();
        for (let i = 0; i < p.listBox.count; i++) {
            const r = p.listBox.itemAtIndex(i)?.row;
            if (r && r.key === key)
                return r;
        }
        return null;
    }

    // A Segmented row's segments, left to right
    function segs(key: string): var {
        return findAll(row(key)?.segments, i => i.label !== undefined && i.checked !== undefined);
    }

    // A target's Switch
    function exportSwitch(id: string): var {
        return find(row("theme.export." + id), i => i instanceof Switch);
    }

    // The settings page's row of a key, or null
    function settingsRow(key: string): var {
        const l = body.item.panels.settings.listBox;
        for (let i = 0; i < l.count; i++) {
            const r = l.itemAtIndex(i);
            if (r && r.key === key)
                return r;
        }
        return null;
    }

    function presets(): var {
        return findAll(row("theme.accent"), i => i.chosen !== undefined).sort((a, b) => a.mapToItem(null, 0, 0).x - b.mapToItem(null, 0, 0).x);
    }

    function value(key: string): var {
        return Settings.valueAt(key);
    }

    function focused(): var {
        return waitFor(() => panel()?.activeFocus ?? false, 3000, "the panel with the keys");
    }

    function centre(item: var): void {
        pointer.mouseClick(item, item.width / 2, item.height / 2);
    }

    steps: [
        // GNOME's colours: four rows, Scheme and Contrast greyed with why, no Accent row
        () => fresh("theme/default"), () => {
            const p = panel();
            check("rows: the keys, no accent on gnome", shown(), keys.slice(0, 4));
            check("rows: titled by the keys' labels", keys.slice(0, 4).map(k => row(k)?.title), keys.slice(0, 4).map(k => Settings.entryOf[k].label));
            check("rows: the path under a live row", [row("theme.source").subtitle, row("theme.source").subtitleMono], ["theme.source", true]);
            check("rows: one height", keys.slice(0, 4).map(k => row(k).height), keys.slice(0, 4).map(k => Theme.rowHeightTall));
            check("source: GNOME, Wallpaper, Custom", segs("theme.source").map(s => s.label), ["GNOME", "Wallpaper", "Custom"]);
            check("source: all usable with matugen and a wallpaper", segs("theme.source").map(s => s.enabled), [true, true, true]);
            check("mode: Auto, Dark, Light", segs("theme.mode").map(s => s.label), ["Auto", "Dark", "Light"]);
            check("scheme: the chip names it", row("theme.scheme").choiceChip.text, "Tonal spot");
            for (const k of ["theme.scheme", "theme.contrast"])
                check(`greyed: ${k} muted, why in its path's place, control off`, [row(k).muted, row(k).subtitle, row(k).subtitleMono, row(k).choiceChip?.enabled ?? row(k).level?.enabled], [true, "Needs the wallpaper or custom colours", false, false]);
            check("dock: Theme after Look in the look section", Views.sections.find(s => s.name === "look")?.items, ["look", "theme"]);
            check("dock: the palette", Views.byId("theme")?.icon, "palette");
            check("open: the first row selected", p.selected, 0);
            check("keyboard: not held while no field has the keys (the panel may close on its own)", p.wantsKeyboard, false);
            return focused();
        }, () => {
            const p = panel();
            // Up/Down go round (the last row an export's); Ctrl+J/K too
            key(Qt.Key_Down);
            check("keys: Down", p.selected, 1);
            key(Qt.Key_Up);
            key(Qt.Key_Up);
            check("keys: Up past the first goes round", p.selected, p.count - 1);
            key(Qt.Key_J, Qt.ControlModifier);
            check("keys: Ctrl+J", p.selected, 0);
            key(Qt.Key_K, Qt.ControlModifier);
            check("keys: Ctrl+K", p.selected, p.count - 1);
            // A greyed row takes no step and no Enter
            p.selected = 3;
            key(Qt.Key_Right);
            key(Qt.Key_Return);
            key(Qt.Key_Up);
            key(Qt.Key_Right);
            key(Qt.Key_Return);
            check("greyed: no step, no Enter", [value("theme.contrast"), value("theme.scheme"), IslandState.menuShown], [0, "scheme-tonal-spot", false]);
            pointer.mouseClick(row("theme.scheme").choiceChip);
            check("greyed: the chip takes no click", IslandState.menuShown, false);
            // The key help: F1, then any key only closes it
            key(Qt.Key_F1);
            check("help: F1 opens it", p.helpShown, true);
            check("help: its rows", p.helpRows.map(r => r.keys), ["↑ ↓ · Ctrl+J/K", "← →", "Enter", "Ctrl+C", "Esc", "Ctrl+Tab", "F1 · ?"]);
            key(Qt.Key_Down);
            check("help: a key only closes it", [p.helpShown, p.selected], [false, 2]);
            key(Qt.Key_Question, Qt.ShiftModifier);
            check("help: ? opens it too", p.helpShown, true);
            key(Qt.Key_Down);
            check("help: closed again, the selection kept", [p.helpShown, p.selected], [false, 2]);
            // The pointer selects the row it moves over
            const r = row("theme.mode");
            pointer.mouseMove(r, 40, r.height / 2);
            pointer.mouseMove(r, 41, r.height / 2);
            check("hover: selects the row", p.selected, 1);
            pointer.mouseMove(screen, -40, -40);
        },
        // Live: a step writes the override, the island takes the colours at once
        () => fresh("theme/default", {
                use: ["materialCustom"]
            }), () => focused(), () => {
            const p = panel();
            check("live: GNOME's accent before", String(Theme.accent), String(Qt.color(Theme.gnomeAccent)));
            key(Qt.Key_Right);
            check("source: Right to Wallpaper", value("theme.source"), "wallpaper");
            key(Qt.Key_Right);
            check("source: Right to Custom", value("theme.source"), "custom");
            check("live: through the overrides", Settings.overrides.theme?.source, "custom");
            check("live: Material's primary", String(Theme.accent), String(Qt.color(Fixture.world.matugen.dark.primary)));
            key(Qt.Key_Right);
            check("source: Right at the end stays", value("theme.source"), "custom");
            return waitFor(() => row("theme.accent") !== null, 3000, "the Accent row");
        }, () => {
            const p = panel();
            check("rows: the accent last for custom", shown(), keys);
            check("greyed: none on custom", keys.map(k => row(k)?.muted), [false, false, false, false, false]);
            key(Qt.Key_Return);
            check("source: Enter goes round to GNOME", value("theme.source"), "gnome");
            key(Qt.Key_Return);
            check("source: Enter to Wallpaper", value("theme.source"), "wallpaper");
            key(Qt.Key_Left);
            check("source: Left", value("theme.source"), "gnome");
            centre(segs("theme.source")[2]);
            check("source: a click", value("theme.source"), "custom");
            // Mode
            key(Qt.Key_Down);
            key(Qt.Key_Right);
            check("mode: Right to Dark", [value("theme.mode"), Theme.light], ["dark", false]);
            key(Qt.Key_Right);
            check("mode: Right to Light, live", [value("theme.mode"), Theme.light], ["light", true]);
            key(Qt.Key_Return);
            check("mode: Enter goes round", value("theme.mode"), "auto");
            // Scheme: Left/Right through the list, stopping at its ends; Enter its Menu
            key(Qt.Key_Down);
            key(Qt.Key_Left);
            check("scheme: Left at the first stays", value("theme.scheme"), "scheme-tonal-spot");
            key(Qt.Key_Right);
            check("scheme: Right", value("theme.scheme"), "scheme-content");
            key(Qt.Key_Left);
            key(Qt.Key_Return);
            return waitFor(() => menu()?.shown ?? false, 3000, "the scheme's Menu");
        }, () => {
            const m = menu();
            check("scheme: the Menu anchored on the chip", IslandState.menuSpec?.anchorItem === row("theme.scheme").choiceChip, true);
            check("scheme: its nine", texts(m.items), ["Tonal spot", "Content", "Expressive", "Fidelity", "Fruit salad", "Monochrome", "Neutral", "Rainbow", "Vibrant"]);
            check("scheme: the current one checked", checked(m.items), ["Tonal spot"]);
            m.pick(4);
            return waitFor(() => !IslandState.menuShown, 3000, "the Menu closed by the pick");
        }, () => {
            const p = panel();
            check("scheme: a pick sets it", [value("theme.scheme"), row("theme.scheme").choiceChip.text], ["scheme-fruit-salad", "Fruit salad"]);
            p.forceActiveFocus();
            p.selected = 3;
            // Contrast: by the key's step within 0..1; Enter types a percent
            key(Qt.Key_Left);
            check("contrast: Left at 0 stays", value("theme.contrast"), 0);
            key(Qt.Key_Right);
            key(Qt.Key_Right);
            check("contrast: Right by 5 %", value("theme.contrast"), 0.1);
            key(Qt.Key_Return);
            check("contrast: Enter types", row("theme.contrast").level.field.editing, true);
            row("theme.contrast").level.field.type("40");
            key(Qt.Key_Return);
            check("contrast: the typed percent", value("theme.contrast"), 0.4);
            check("contrast: the keys back with the panel", p.activeFocus, true);
            // Accent: the presets, purple ringed; Left/Right through them, from a typed one to an end
            Settings.setOverride("theme.accent", "#9141ac");
            p.selected = 4;
        }, () => {
            const p = panel();
            check("accent: GNOME's nine", presets().map(s => s.modelData), Object.values(Theme.gnomeAccents));
            check("accent: the one in use ringed", presets().map(s => find(s, "chosen").visible), [false, false, false, false, false, false, false, true, false]);
            key(Qt.Key_Right);
            check("accent: Right", value("theme.accent"), Theme.gnomeAccents.slate);
            check("accent: the field follows", row("theme.accent").field.text, Theme.gnomeAccents.slate);
            key(Qt.Key_Right);
            check("accent: Right at the last stays", value("theme.accent"), Theme.gnomeAccents.slate);
            centre(presets()[0]);
            check("accent: a click on a swatch", value("theme.accent"), Theme.gnomeAccents.blue);
            check("accent: the field follows a click", row("theme.accent").field.text, Theme.gnomeAccents.blue);
            key(Qt.Key_Return);
            return waitFor(() => row("theme.accent").field.activeFocus, 3000, "Enter: the hex field");
        }, () => {
            const p = panel();
            const f = row("theme.accent").field;
            check("keyboard: held while the hex field has the keys", p.wantsKeyboard, true);
            f.setText("#123456");
            key(Qt.Key_Return);
            check("accent: a typed colour", value("theme.accent"), "#123456");
            check("accent: none ringed", presets().map(s => find(s, "chosen").visible).includes(true), false);
            check("accent: the keys back with the panel", p.activeFocus, true);
            key(Qt.Key_Left);
            check("accent: Left from a typed one: the last", value("theme.accent"), Theme.gnomeAccents.slate);
            Settings.setOverride("theme.accent", "#123456");
            key(Qt.Key_Right);
            check("accent: Right from a typed one: the first", value("theme.accent"), Theme.gnomeAccents.blue);
            // A refused text: why in the path's place, the value kept; Esc puts the text back
            f.selectAll();
            f.setText("red");
            key(Qt.Key_Return);
            check("refused: the value kept", value("theme.accent"), Theme.gnomeAccents.blue);
            check("refused: why, in the warn colour", [row("theme.accent").subtitle, String(row("theme.accent").subtitleColor)], ["should look like #rrggbb", String(Theme.warn)]);
            f.selectAll();
            f.setText("blue");
            key(Qt.Key_Escape);
            check("refused: Esc puts the text back, drops why", [f.text, p.refused], [Theme.gnomeAccents.blue, null]);
            check("keyboard: given back after Esc", p.wantsKeyboard, false);
            // A move key in the field: the text committed, the selection moved, the keys with the panel
            f.selectAll();
            f.setText("#224466");
            key(Qt.Key_Right);
            check("typing: Right past the text steps no preset", [value("theme.accent"), f.text, f.activeFocus], [Theme.gnomeAccents.blue, "#224466", true]);
            key(Qt.Key_Up);
            check("move: Up commits the typed colour", value("theme.accent"), "#224466");
            check("move: Up selects Contrast, the keys with the panel", [p.selected, p.activeFocus, f.activeFocus], [3, true, false]);
            p.selected = 4;
            f.selectAll();
            f.setText("#335577");
            key(Qt.Key_J, Qt.ControlModifier);
            check("move: Ctrl+J commits, past the Export header", [value("theme.accent"), p.selected, p.activeFocus], ["#335577", 6, true]);
            // The pointer selecting another row: committed, the keys with the panel
            p.selected = 4;
            f.selectAll();
            f.setText("#446688");
            const r = row("theme.mode");
            pointer.mouseMove(r, 40, r.height / 2);
            pointer.mouseMove(r, 41, r.height / 2);
            check("hover: another row commits the field", [value("theme.accent"), p.selected, p.activeFocus, f.activeFocus], ["#446688", 1, true, false]);
            pointer.mouseMove(screen, -40, -40);
            // The accent row leaves under the selection: the last row selected
            p.selected = 4;
            Settings.setOverride("theme.source", "gnome");
            return waitFor(() => shown().length === 4, 3000, "the Accent row gone");
        }, () => {
            check("rows: the selection kept off the Export header", panel().selected, 3);
            // The last row selected while the accent row leaves: the new last
            Settings.setOverride("theme.source", "custom");
            return waitFor(() => shown().length === 5, 3000, "the Accent row back");
        }, () => {
            panel().selected = panel().count - 1;
            Settings.setOverride("theme.source", "gnome");
            return waitFor(() => shown().length === 4, 3000, "the Accent row gone again");
        }, () => {
            check("rows: the selection kept in the list", panel().selected, panel().count - 1);
            // Reopened: the first row selected again
            panel().selected = 2;
            IslandState.close();
            return waitFor(() => !panel().active, 3000, "closed");
        }, () => {
            IslandState.open("theme");
            return waitFor(() => panel().active, 3000, "reopened");
        }, () => {
            check("open: the first row selected again", panel().selected, 0);
        },
        // No wallpaper image: Wallpaper greyed, skipped, and why
        () => fresh("theme/wallpaper-missing"), () => focused(), () => {
            const p = panel();
            check("wallpaper: greyed", segs("theme.source").map(s => s.enabled), [true, false, true]);
            check("wallpaper: drawn greyed", segs("theme.source").map(s => s.contentItem.opacity), [1, Theme.disabledOpacity, 1]);
            check("wallpaper: why under Colours", [row("theme.source").subtitle, row("theme.source").subtitleMono, row("theme.source").muted], ["Wallpaper needs an image", false, false]);
            centre(segs("theme.source")[1]);
            check("wallpaper: no click", value("theme.source"), "gnome");
            key(Qt.Key_Right);
            check("wallpaper: Right skips it", value("theme.source"), "custom");
            key(Qt.Key_Left);
            check("wallpaper: Left skips it", value("theme.source"), "gnome");
            key(Qt.Key_Return);
            key(Qt.Key_Return);
            check("wallpaper: Enter skips it, round", value("theme.source"), "gnome");
            // matugen missing too: Custom greyed as well, and that is the reason shown
            p.missing = {
                cmd: "matugen",
                text: "matugen not found",
                reason: ""
            };
        }, () => {
            check("matugen: Wallpaper and Custom greyed", segs("theme.source").map(s => s.enabled), [true, false, false]);
            check("matugen: why under Colours", row("theme.source").subtitle, "matugen not found");
            key(Qt.Key_Right);
            key(Qt.Key_Return);
            check("matugen: GNOME stays", value("theme.source"), "gnome");
            Fixture.apply({});
        }, () => {
            check("matugen: with a wallpaper only Wallpaper and Custom greyed", segs("theme.source").map(s => s.enabled), [true, false, false]);
            panel().missing = null;
        },
        // The Export section: a header after the keys, a row per target with its line; the switches show
        // the keys
        () => fresh("theme/export"), () => focused(), () => {
            const p = panel();
            const d = "/home/you/.local/state/myelin/theme";
            check("export: a target per theme.export.* key", Object.keys(Settings.values.theme.export), targets);
            check("export: the header after the keys, then the targets", p.rows.map(r => r.head ? "head" : r.key), keys.slice(0, 4).concat(["head"], targets.map(i => "theme.export." + i)));
            check("export: the header", [findAll(p.listBox.itemAtIndex(4), i => i.title === "Export").length, p.listBox.itemAtIndex(4).row], [1, null]);
            check("export: titled by the keys' labels", targets.map(i => row("theme.export." + i)?.title), targets.map(i => Settings.entryOf["theme.export." + i].label));
            check("export: each app's line under it", targets.map(i => [row("theme.export." + i)?.subtitle, row("theme.export." + i)?.subtitleMono]), [`@import url("file://${d}/gtk4.css");`, `@import url("file://${d}/gtk3.css");`, `color_scheme_path=${d}/qt6ct-colors.conf`, `include optional=true "${d}/niri.kdl"`, `pcall(require, "${d}/hyprland.lua")`, `include ${d}/kitty.conf`, `include=${d}/foot.ini`, `import = ["${d}/alacritty.toml"]`, `config-file = ?${d}/ghostty.conf`].map(l => [l, true]));
            check("export: the switches show the keys", targets.map(i => exportSwitch(i).checked), targets.map(i => i === "niri" || i === "kitty"));
            // Down from the last key skips the header; Up back
            p.selected = 3;
            key(Qt.Key_Down);
            check("export: Down past the header", p.selected, 5);
            key(Qt.Key_Up);
            check("export: Up past the header", p.selected, 3);
            // The pointer over the header selects nothing
            const h = p.listBox.itemAtIndex(4);
            pointer.mouseMove(h, 40, h.height / 2);
            pointer.mouseMove(h, 41, h.height / 2);
            check("export: the header takes no hover", p.selected, 3);
            pointer.mouseMove(screen, -40, -40);
            // Enter switches the selected target; its Switch too
            p.selected = 5;
            key(Qt.Key_Return);
            check("export: Enter switches it on", value("theme.export.gtk4"), true);
            key(Qt.Key_Return);
            check("export: Enter again off", value("theme.export.gtk4"), false);
            centre(exportSwitch("gtk3"));
            check("export: a click on the switch", value("theme.export.gtk3"), true);
            // Ctrl+C and the copy button: the line
            p.selected = p.rows.findIndex(r => r.key === "theme.export.niri");
            p.lastCopy = "";
            key(Qt.Key_C, Qt.ControlModifier);
            check("export: Ctrl+C copies the line", p.lastCopy, `include optional=true "${d}/niri.kdl"`);
            const copy = find(row("theme.export.niri"), i => i.icon?.name === "copy");
            check("export: the copy button beside the switch while selected", copy?.visible, true);
            p.lastCopy = "";
            centre(copy);
            check("export: the copy button copies it", p.lastCopy, `include optional=true "${d}/niri.kdl"`);
            p.selected = 3;
            check("export: no copy button off the selection", copy.visible, false);
            // matugen missing: why in the header, the switches greyed, Enter does nothing
            p.missing = {
                cmd: "matugen",
                text: "matugen not found",
                reason: ""
            };
        }, () => {
            const p = panel();
            check("export: without matugen, why in the header", findAll(p.listBox.itemAtIndex(4), i => i.text === "matugen not found: nothing is exported").length, 1);
            check("export: without matugen, rows muted, switches off", [row("theme.export.foot").muted, exportSwitch("foot").enabled], [true, false]);
            p.selected = p.rows.findIndex(r => r.key === "theme.export.foot");
            key(Qt.Key_Return);
            check("export: without matugen, Enter switches nothing", value("theme.export.foot"), false);
            p.missing = null;
        },
        // The keys stay on the settings page
        () => fresh("settings/groups"), () => {
            const g = body.item.panels.settings.groups.find(x => x.id === "core:Look");
            check("settings: the theme keys still there", keys.filter(k => g.rows.concat(g.advanced).some(r => r.key === k)), keys);
            check("settings: Scheme not under Advanced", g.rows.some(r => r.key === "theme.scheme"), true);
            body.item.panels.settings.openGroup("core:Look");
            return waitFor(() => settingsRow("theme.scheme") !== null, 3000, "Look's rows");
        }, () => {
            const r = settingsRow("theme.scheme");
            check("settings: Scheme's nine choices as a Chip", [r.choiceChip?.visible, r.choiceChip?.text], [true, "Scheme-tonal-spot"]);
        }]
}

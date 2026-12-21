pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.registry
import qs.services
import qs.theme
import qs.widgets
import "../../services/Match.js" as Match

// Settings: every key, with the value in effect, grouped: the core's groups
// (CoreSettings.groups) and one per module, named, with its glyph and placed
// by its first panel (title, icon, its place in the dock), or for a module
// without a panel by its first section with a title (SectionSpec: at its
// shared panel's place, by the section's order); its <module>.enable first.
// A module that is off shows only that switch. A group's `advanced` keys sit
// under its Advanced row at its end (its count, a chevron), closed until
// Enter or a click opens it (again: closes it) or Right does; opening a
// group closes it. A key whose Key.needs isn't met is greyed (its control
// too, no change from the page) with the reason in place of its key path
// ("Needs Lock after"), or left out with `hide`. The root lists the groups (each
// with its glyph, the number of its changed rows in the accent while
// overrides.json changes some, the count of its rows but the advanced
// ones, a chevron); Enter, Right or a click opens one (the field's back
// button, Left at the start of the text, Backspace on the empty field or
// Esc on it go back). Typing searches the open group, or at the root every
// group ("Group · Label" rows; Right opens the row's group with it
// selected, its Advanced row opened for an advanced key), advanced keys
// too: every word of the query in the label, the key path or the group's
// title, any case, accents ignored (Match.fold); the matched letters light.
// No match: "No settings match".
//
// A row (SettingsRow, design "System" F): its label, its key path in the
// code role under it, and one control for its kind: a switch (boolean), a
// segmented control (two to four strings that fit, each the value with a
// capital first letter; more, or too wide: a Chip opening a Menu of them),
// a Stepper (a number: Key.step, else 1 for a whole number, within
// min..max, with its unit; its value takes typing; a Key's shownAs shows it
// in its own unit and step: seconds as minutes, a fraction as a percent,
// typed in that unit too), a boxed field (text:
// Enter or leaving it sets it, Esc puts it back; a refused text shows why
// on the second line in warn and changes nothing), island.output a Chip
// opening a Menu of the monitors, or a list or map (and the palette as one
// row) with its summary on the second line ("None" when empty) and Open
// file (edited in the settings file; Copy in its place while no writable
// settings file or no xdg-open is there). A change applies at once and goes
// to overrides.json (Settings.setOverride, written when the page closes at
// the latest); a changed row has a dot after its label and Reset (back to
// the files' value) before its control. A value a file got wrong shows a
// warn line in place of the key: the value, the file and its limit or why.
//
// Read-only (declared) when settings.overrides is false, overrides.json
// can't be used (not valid JSON, can't be read), or the user's settings.json
// exists and isn't writable (a Nix store link): a notice row first, the
// lock as its lead ("Declared in settings.json", or what is wrong with
// overrides.json; "read-only" under it); values show as text, and the copy
// button on the row under the pointer (or Ctrl+C on the selected row) puts
// the row as JSON on the clipboard, to paste into the declared config. What
// overrides.json holds keeps its dot and Reset (also while
// settings.overrides is false, so it can be cleaned up); while
// overrides.json can't be used, Reset is hidden: nothing writes over it.
ListPanel {
    id: root

    // The user's settings file, as the check on opening found it: "rw"
    // (writable), "ro" (read-only: declared) or "none" (not there)
    property string fileState: "none"
    // Checks the file on each opening (the gallery turns it off and sets
    // fileState itself)
    property bool probeFile: true
    // Open file is offered: the user's file is there, writable, and
    // xdg-open is on PATH
    property bool canOpen: fileState === "rw" && Tools.available("xdg-open")
    readonly property bool readOnly: !Settings.overridesOn || Settings.overridesBroken || fileState === "ro"
    // The read-only notice row: { title, detail }; why (Settings: settings.
    // overrides false or a broken overrides.json; else the file is declared)
    readonly property var notice: ({
            title: Settings.overridesBlocked || "Declared in settings.json",
            detail: "read-only"
        })
    // The text the last copy put on the clipboard
    property string lastCopy: ""
    // A refused change: { key, text } (the row shows the text), or null
    property var refused: null

    // The group open, by id; "" at the root
    property string groupId: ""
    // The keys left off the page now, joined by spaces: a module's while it
    // is off (but its <module>.enable), a key whose needs with `hide` isn't
    // met. A text, so the groups are made again only when it changes, not
    // on every change of a value (a held stepper keeps its row)
    readonly property string hiddenKeys: Settings.entries.filter(e => e.module !== "" && e.key !== `${e.module}.enable` && !Settings.isOn(`${e.module}.enable`) || e.needs?.hide && !Settings.needsMet(e.needs)).map(e => e.key).join(" ")
    readonly property var groups: buildGroups(Settings.entries, Views.all, hiddenKeys.split(" "))
    readonly property var current: groups.find(g => g.id === groupId) ?? null
    // The group whose Advanced row is open, by id; "" for none
    property string advancedOpen: ""
    readonly property string query: search.text
    // The query's words, folded
    readonly property var words: Match.fold(query).split(/\s+/).filter(w => w !== "")
    readonly property var results: {
        if (current === null && words.length === 0)
            return groups;
        if (words.length === 0)
            return current.rows.concat(current.advanced.length === 0 ? [] : [current.fold], advancedOpen === current.id ? current.advanced : []);
        const pool = (current ? [current] : groups).reduce((all, g) => all.concat(g.rows, g.advanced), []);
        return pool.filter(r => words.every(w => r.folded.includes(w)));
    }
    // A row to select once its group opens (Right on a search result)
    property string pendingKey: ""
    keys: {
        const rows = [
            {
                keys: "↑ ↓ · Ctrl+J/K",
                text: "Move the selection"
            },
            {
                keys: "Enter · →",
                text: "Open the group"
            }
        ];
        if (!readOnly)
            rows.push({
                keys: "Enter",
                text: "Switch, the next choice or their menu, type"
            }, {
                keys: "Ctrl+← · Ctrl+→",
                text: "Step a number or a choice"
            });
        rows.push({
            keys: "Ctrl+R",
            text: "Reset the row to the files' value"
        });
        if (readOnly)
            rows.push({
                keys: "Ctrl+C",
                text: "Copy the row as JSON"
            });
        return rows.concat([
            {
                keys: "← · Backspace",
                text: "Back to the groups"
            },
            {
                keys: "Esc",
                text: groupId === "" ? escText : escClears ? "Clear the field; back when empty" : "Back when the field is empty; else close"
            }
        ]);
    }
    helpQuestion: true

    // What a key's value is: "bool", "enum", "number", "text", "list" (also
    // a map) or "output" (island.output: a monitor)
    function kindOf(key: string): string {
        if (key === "island.output")
            return "output";
        const d = Settings.defaultAt(key);
        if (typeof d === "boolean")
            return "bool";
        if (typeof d === "object")
            return "list";
        if ((Settings.rules[key]?.oneOf ?? []).length > 0)
            return "enum";
        return typeof d === "number" ? "number" : "text";
    }

    // The groups and their rows, the keys in `hidden` left out. A row:
    // { kind, key, keys (what it shows: the palette row all palette.* keys),
    // label, unit, step (a number's: stepOf; both as shownAs says), advanced,
    // needs, group (its title), groupId, folded (what search looks in) }; a
    // group: { kind "group", id, title, icon, rows, advanced (its advanced
    // rows), fold (its Advanced row: { kind "advanced", id, title, rows (the
    // advanced ones), groupId, group }), folded }.
    function buildGroups(entries: var, views: var, hidden: var): var {
        const shown = entries.filter(e => !(hidden ?? []).includes(e.key));
        const word = e => e.key.split(".")[0];
        const out = [];
        const make = (id, title, icon, list) => {
            const rows = [];
            for (const e of list) {
                if (word(e) === "palette") {
                    const palette = rows.find(r => r.kind === "palette");
                    if (palette) {
                        palette.keys.push(e.key);
                        continue;
                    }
                }
                const kind = word(e) === "palette" ? "palette" : kindOf(e.key);
                const key = kind === "palette" ? "palette" : e.key;
                const label = kind === "palette" ? "Palette" : e.label;
                rows.push({
                    kind: kind,
                    key: key,
                    keys: [e.key],
                    label: label,
                    unit: kind === "palette" ? "" : e.shownAs?.unit ?? e.unit,
                    step: kind === "number" ? e.shownAs?.step ?? stepOf(e) : 0,
                    advanced: e.advanced,
                    needs: e.needs,
                    group: title,
                    groupId: id,
                    folded: Match.fold(`${label} ${key} ${title}`)
                });
            }
            const advanced = rows.filter(r => r.advanced);
            if (rows.length > 0)
                out.push({
                    kind: "group",
                    id: id,
                    title: title,
                    icon: icon,
                    rows: rows.filter(r => !r.advanced),
                    advanced: advanced,
                    fold: {
                        kind: "advanced",
                        id: id,
                        title: "Advanced",
                        rows: advanced,
                        groupId: id,
                        group: title,
                        folded: ""
                    },
                    folded: Match.fold(title)
                });
        };
        const coreWords = CoreSettings.groups.reduce((all, g) => all.concat(g.words ?? []), []);
        for (const g of CoreSettings.groups) {
            if (!g.modules) {
                make(`core:${g.title}`, g.title, g.icon, shown.filter(e => e.module === "" && g.words.includes(word(e))));
                continue;
            }
            // One per module, by its first panel's place in the dock, or
            // without one by its first titled section's (its shared
            // panel's place, then the section's order)
            const names = [...new Set(shown.filter(e => e.module !== "").map(e => e.module))];
            const info = n => {
                const own = views.findIndex(v => v.module === n);
                if (own >= 0)
                    return {
                        place: own,
                        order: 0,
                        title: views[own].title,
                        icon: views[own].icon
                    };
                const at = views.findIndex(v => (v.sections ?? []).some(s => s.module === n));
                const section = at < 0 ? null : Settings.titledSection(views[at].sections.filter(s => s.module === n));
                return {
                    place: at < 0 ? views.length : at,
                    order: section?.order ?? 0,
                    title: section?.title || Settings.titleOf(n),
                    icon: section?.icon || "settings"
                };
            };
            const placed = names.map(n => Object.assign({
                    name: n
                }, info(n)));
            placed.sort((a, b) => a.place - b.place || a.order - b.order);
            for (const m of placed)
                make(`module:${m.name}`, m.title, m.icon, shown.filter(e => e.module === m.name));
        }
        // A core first word no group names: a group of its own, last
        for (const w of [...new Set(shown.filter(e => e.module === "" && !coreWords.includes(word(e))).map(word))])
            make(`core:${w}`, Settings.titleOf(w), "settings", shown.filter(e => e.module === "" && word(e) === w));
        return out;
    }

    // overrides.json gives the row a value (one of the palette's keys);
    // while settings.overrides is false, what it holds (ignored, but Reset
    // still cleans it up)
    function changed(row: var): bool {
        return row.keys.some(k => Settings.overridesOn ? Settings.isOverridden(k) : !Settings.schema.fileOnly.includes(k) && Settings.holdsIn(Settings.overrides, k));
    }

    // The value as the page shows it in text: a number with its unit
    // ("5%", "300 ms", "15 min"), on/off, a choice with a capital, a list's
    // summary
    function valueText(row: var): string {
        if (row.kind === "palette")
            return `${row.keys.length} colours`;
        const v = Settings.valueAt(row.key);
        switch (row.kind) {
        case "bool":
            return v ? "on" : "off";
        case "enum":
            return choiceText(v);
        case "number":
            return Format.withUnit(Settings.toShown(row.key, v), row.unit);
        case "list":
            // Empty is "None", whatever an empty list stands for (a changed
            // one has the dot)
            if (Array.isArray(v) && v.length === 0)
                return "None";
            if (Array.isArray(v))
                return v.every(x => typeof x === "string") ? v.join(", ") : `${v.length} ${v.length === 1 ? "item" : "items"}`;
            return `${Object.keys(v).length} items`;
        }
        return String(v);
    }

    function choiceText(v: string): string {
        return Settings.titleOf(v);
    }

    // A file as the warn line names it
    function fileName(path: string): string {
        return path === Settings.path ? "settings.json" : path === Settings.overridesPath ? "overrides.json" : path;
    }

    // A value in a warn line: a string quoted, the rest as JSON
    function shown(v: var): string {
        const text = JSON.stringify(v) ?? String(v);
        return text.length > 40 ? text.slice(0, 39) + "…" : text;
    }

    // The warn line of a value a file got wrong (Settings.issues), e.g.
    // "300 in settings.json is above 150": the value in effect is the
    // control's, not said again
    function issueText(key: string, issue: var): string {
        const file = fileName(issue.path);
        if (issue.names)
            return `${issue.names.join(", ")} in ${file}: unknown, left out`;
        const rule = Settings.rules[key] ?? {};
        const v = issue.value;
        const why = typeof v === "number" && rule.max !== undefined && v > rule.max ? `is above ${rule.max}` : typeof v === "number" && rule.min !== undefined && v < rule.min ? `is below ${rule.min}` : issue.text.replace(/, not [^,]*$/, "");
        return `${shown(v)} in ${file} ${why}`;
    }

    // Sets a key from the page: "" or why not (shown on its row)
    function change(key: string, value: var): string {
        const why = Settings.setOverride(key, value);
        // The key and the value are on the row already
        refused = why === "" ? null : {
            key: key,
            text: (why.startsWith(key + " ") ? why.slice(key.length + 1) : why).replace(/, not [^,]*$/, "")
        };
        return why;
    }

    // Takes the row's keys out of overrides.json
    function reset(row: var): void {
        if (!row?.keys)
            return;
        for (const k of row.keys)
            Settings.resetOverride(k);
        if (refused?.key === row.key)
            refused = null;
    }

    // Puts the row on the clipboard as JSON, e.g. {"sound":{"max":150}}
    function copy(row: var): void {
        if (!row?.keys)
            return;
        const tree = row.kind === "palette" ? {
            palette: Settings.values.palette
        } : Settings.nest(row.key, Settings.valueAt(row.key));
        lastCopy = JSON.stringify(tree);
        Quickshell.clipboardText = lastCopy;
    }

    // The row of `key` selected in its group, opened (its Advanced row too);
    // its text field or its number takes the keyboard (the gallery and the
    // tests)
    function editKey(key: string): void {
        const row = groups.reduce((all, g) => all.concat(g.rows, g.advanced), []).find(r => r.key === key);
        if (!row)
            return;
        pendingKey = key;
        openGroup(row.groupId);
        list.itemAtIndex(selected - topCount)?.edit();
    }

    // The selected row's text field sets its text (its number: the typed
    // one), as Enter on it does
    function acceptEdit(): void {
        list.itemAtIndex(selected - topCount)?.accept();
    }

    // The keyboard back to the search field (a row's text field is done)
    function focusSearch(): void {
        search.forceActiveFocus();
    }

    function openFile(): void {
        Launch.run(["xdg-open", Settings.path], {
            id: "xdg-open",
            name: "xdg-open"
        });
    }

    // Opens group `id`, its Advanced row closed unless pendingKey is one of
    // its advanced keys
    function openGroup(id: string): void {
        groupId = id;
        search.setText("");
        advancedOpen = current?.advanced.some(r => r.key === pendingKey) ? id : "";
        const i = pendingKey !== "" ? results.findIndex(r => r.key === pendingKey) : 0;
        pendingKey = "";
        list.positionViewAtBeginning();
        selectAt(Math.max(0, i), false);
    }

    // The open group's Advanced row opens, or closes (`open`: which), its
    // row staying selected
    function foldAdvanced(open: bool): void {
        if (!current || current.advanced.length === 0)
            return;
        advancedOpen = open ? current.id : "";
    }

    // Back to the groups, the one just left selected
    function back(): void {
        if (groupId === "")
            return;
        const was = groupId;
        groupId = "";
        search.setText("");
        selectAt(Math.max(0, groups.findIndex(g => g.id === was)), false);
    }

    // Enter: a group opens; the Advanced row opens or closes; a row acts by
    // its kind (a switch flips, a
    // choice moves to the next one, wrapping, or opens its Menu where it is
    // a Chip, as island.output does; a text takes the keyboard, a list
    // opens its file)
    function activate(row: var): void {
        if (!row)
            return;
        if (row.kind === "group") {
            openGroup(row.id);
            return;
        }
        if (row.kind === "advanced") {
            foldAdvanced(advancedOpen !== row.id);
            return;
        }
        if (readOnly || Settings.schema.fileOnly.includes(row.key) || !Settings.needsMet(row.needs))
            return;
        const v = Settings.valueAt(row.key);
        if ((row.kind === "enum" || row.kind === "output") && list.itemAtIndex(selected - topCount)?.openChoices())
            return;
        if (row.kind === "bool")
            change(row.key, !v);
        else if (row.kind === "enum") {
            const all = Settings.rules[row.key].oneOf;
            change(row.key, all[(all.indexOf(v) + 1) % all.length]);
        } else if (row.kind === "text")
            list.itemAtIndex(selected - topCount)?.edit();
        else if ((row.kind === "list" || row.kind === "palette") && canOpen)
            openFile();
    }

    // Right: a group opens, so does the Advanced row; a search result opens
    // its group, the row selected
    function forward(row: var): void {
        if (!row)
            return;
        if (row.kind === "group")
            openGroup(row.id);
        else if (row.kind === "advanced")
            foldAdvanced(true);
        else if (groupId === "") {
            pendingKey = row.key;
            openGroup(row.groupId);
        }
    }

    // Ctrl+Left and Ctrl+Right: a number by its step (in the unit shown), a
    // choice to the one before or after (no wrapping)
    function stepRow(row: var, steps: int): bool {
        if (!row?.keys || readOnly || Settings.schema.fileOnly.includes(row.key) || !Settings.needsMet(row.needs))
            return false;
        const v = Settings.valueAt(row.key);
        if (row.kind === "enum") {
            const all = Settings.rules[row.key].oneOf;
            const i = Math.max(0, Math.min(all.length - 1, all.indexOf(v) + steps));
            change(row.key, all[i]);
            return true;
        }
        if (row.kind !== "number")
            return false;
        const rule = Settings.rules[row.key];
        const shown = x => x === undefined ? undefined : Settings.toShown(row.key, x);
        change(row.key, Settings.fromShown(row.key, Steps.stepped(shown(v), steps, row.step, shown(rule.min) ?? -Infinity, shown(rule.max) ?? Infinity)));
        return true;
    }

    // A number entry's step: its Key's step, else 1 (a whole number: the
    // settings docs check wants a number key to have one or the other)
    function stepOf(entry: var): real {
        return entry.step > 0 ? entry.step : 1;
    }

    // The panel's own keys, before the search field's: the key help (F1,
    // or "?" on the empty field), Ctrl+R, Ctrl+C (read-only), Ctrl+Left and
    // Ctrl+Right
    function ownKeys(event: var): bool {
        if (helpKey(event, query === ""))
            return true;
        if (!(event.modifiers & Qt.ControlModifier))
            return false;
        const row = results[selected];
        if (event.key === Qt.Key_R) {
            reset(row);
            return true;
        }
        if (event.key === Qt.Key_C && readOnly && row?.keys) {
            copy(row);
            return true;
        }
        if (event.key === Qt.Key_Left || event.key === Qt.Key_Right)
            return stepRow(row, event.key === Qt.Key_Left ? -1 : 1);
        return false;
    }

    field: search
    listBox: list
    count: results.length
    // Esc on the empty field in a group goes back to the groups first
    beforeCancel: () => {
        if (root.groupId === "" || root.query !== "")
            return false;
        root.back();
        return true;
    }
    wantsKeyboard: true
    onActiveChanged: {
        if (active) {
            hideHelp();
            refused = null;
            groupId = "";
            advancedOpen = "";
            pendingKey = "";
            selected = 0;
            search.reset();
            list.positionViewAtBeginning();
            if (probeFile)
                fileCheck.run();
        } else {
            Settings.flush();
        }
    }
    // Typing starts at the top
    onQueryChanged: {
        selected = 0;
        list.positionViewAtBeginning();
    }

    Job {
        id: fileCheck

        command: ["sh", "-c", 'if [ -e "$1" ]; then if [ -w "$1" ]; then echo rw; else echo ro; fi; else echo none; fi', "sh", Settings.path]
        onFinished: (code, out) => root.fileState = code === 0 ? out.trim() : "none"
    }

    Connections {
        target: Settings

        function onFileChanged(): void {
            if (root.active && root.probeFile)
                fileCheck.run();
        }
    }

    Field {
        id: search

        glyph: root.groupId === "" ? Icons.search : ""
        backTo: root.current ? root.current.title : ""
        underline: true
        listKeys: true
        backOnLeft: root.groupId !== ""
        backOnEmpty: root.groupId !== ""
        placeholder: root.current ? `Search ${root.current.title}` : "Search settings"
        keyFilter: event => root.ownKeys(event)
        onAccepted: root.activate(root.results[root.selected])
        onForward: root.forward(root.results[root.selected])
        onBack: root.back()
    }

    // Read-only: what makes it so, the lock as its lead
    ItemRow {
        id: noticeRow

        objectName: "notice"
        visible: root.readOnly
        clickable: false
        title: root.notice.title
        subtitle: root.notice.detail
        lead: Icon {
            width: Theme.iconMedium
            height: Theme.iconMedium
            path: Icons.lock
            color: Theme.inkDim
        }
    }

    Label {
        id: saveLine

        Layout.fillWidth: true
        visible: Settings.saveError !== ""
        text: `Couldn't save: ${Settings.saveError}; the change holds until the shell restarts`
        role: "secondary"
        tone: "warn"
        elide: Text.ElideMiddle
    }

    EmptyState {
        visible: root.results.length === 0
        text: "No settings match"
    }

    ListBox {
        id: list

        values: root.results
        visible: root.results.length > 0
        // A key's row has its path under the name: the list is cut through
        // the middle of one of those
        rowHeight: root.results.every(r => r.kind === "group") ? Theme.rowHeight : Theme.rowHeightTall

        HoverSelect {
            listView: list
            onPicked: index => root.selected = index + root.topCount
        }

        delegate: SettingsRow {
            width: list.width
            view: root
            selected: index + root.topCount === root.selected
        }
    }
}

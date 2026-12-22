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

// The settings page: every key with its value in effect, in groups (the
// core's and one per module, <module>.enable first; a module that is off
// shows only that switch). Typing searches the open group, or at the root
// every group (Match.fold). A change applies at once and goes to
// overrides.json (Settings.setOverride). Read-only (settings.overrides
// false, overrides.json broken, or settings.json not writable): values show
// as text with a copy-as-JSON button; Reset stays for what overrides.json
// holds unless it is broken (nothing writes over it).
ListPanel {
    id: root

    // "rw", "ro" (declared) or "none", as found on opening
    property string fileState: "none"
    // The gallery turns it off and sets fileState itself
    property bool probeFile: true
    property bool canOpen: fileState === "rw" && Tools.available("xdg-open")
    readonly property bool readOnly: !Settings.overridesOn || Settings.overridesBroken || fileState === "ro"
    // The read-only notice row: { title, detail }
    readonly property var notice: ({
            title: Settings.overridesBlocked || "Declared in settings.json",
            detail: "read-only"
        })
    property string lastCopy: ""
    // A refused change: { key, text }, or null
    property var refused: null

    // The open group's id; "" at the root
    property string groupId: ""
    // The keys left off the page (a module's while it is off, a `hide` key whose
    // needs aren't met). A text, so the groups are rebuilt only when it changes
    // (a held stepper keeps its row).
    readonly property string hiddenKeys: Settings.entries.filter(e => e.module !== "" && e.key !== `${e.module}.enable` && !Settings.isOn(`${e.module}.enable`) || e.needs?.hide && !Settings.needsMet(e.needs)).map(e => e.key).join(" ")
    readonly property var groups: buildGroups(Settings.entries, Views.all, hiddenKeys.split(" "))
    readonly property var current: groups.find(g => g.id === groupId) ?? null
    property string advancedOpen: ""
    readonly property string query: search.text
    readonly property var words: Match.fold(query).split(/\s+/).filter(w => w !== "")
    readonly property var results: {
        if (current === null && words.length === 0)
            return groups;
        if (words.length === 0)
            return current.rows.concat(current.advanced.length === 0 ? [] : [current.fold], advancedOpen === current.id ? current.advanced : []);
        const pool = (current ? [current] : groups).reduce((all, g) => all.concat(g.rows, g.advanced), []);
        return pool.filter(r => words.every(w => r.folded.includes(w)));
    }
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

    // The groups and their rows (`hidden` left out): rows { kind, key, label,
    // unit, step, advanced, needs, group, groupId, folded }, groups { kind
    // "group", id, title, icon, rows, advanced, fold (its Advanced row), folded }
    function buildGroups(entries: var, views: var, hidden: var): var {
        const shown = entries.filter(e => !(hidden ?? []).includes(e.key));
        const word = e => e.key.split(".")[0];
        const out = [];
        const make = (id, title, icon, list) => {
            const rows = [];
            for (const e of list) {
                const kind = kindOf(e.key);
                rows.push({
                    kind: kind,
                    key: e.key,
                    label: e.label,
                    unit: e.shownAs?.unit ?? e.unit,
                    step: kind === "number" ? e.shownAs?.step ?? stepOf(e) : 0,
                    advanced: e.advanced,
                    needs: e.needs,
                    group: title,
                    groupId: id,
                    folded: Match.fold(`${e.label} ${e.key} ${title}`)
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
            // One per module, by its first panel's place in the dock, else its first
            // titled section's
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
        for (const w of [...new Set(shown.filter(e => e.module === "" && !coreWords.includes(word(e))).map(word))])
            make(`core:${w}`, Settings.titleOf(w), "settings", shown.filter(e => e.module === "" && word(e) === w));
        return out;
    }

    // Reset shows for it, also while settings.overrides is false (to clean up)
    function changed(row: var): bool {
        return Settings.overridesOn ? Settings.isOverridden(row.key) : !Settings.schema.fileOnly.includes(row.key) && Settings.holdsIn(Settings.overrides, row.key);
    }

    function valueText(row: var): string {
        const v = Settings.valueAt(row.key);
        switch (row.kind) {
        case "bool":
            return v ? "on" : "off";
        case "enum":
            return choiceText(v);
        case "number":
            return Format.withUnit(Settings.toShown(row.key, v), row.unit);
        case "list":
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

    function fileName(path: string): string {
        return path === Settings.path ? "settings.json" : path === Settings.overridesPath ? "overrides.json" : path;
    }

    function shown(v: var): string {
        const text = JSON.stringify(v) ?? String(v);
        return text.length > 40 ? text.slice(0, 39) + "…" : text;
    }

    // The warn line of a value a file got wrong, e.g. "300 in settings.json is
    // above 150"
    function issueText(key: string, issue: var): string {
        const file = fileName(issue.path);
        if (issue.names)
            return `${issue.names.join(", ")} in ${file}: unknown, left out`;
        const rule = Settings.rules[key] ?? {};
        const v = issue.value;
        const why = typeof v === "number" && rule.max !== undefined && v > rule.max ? `is above ${rule.max}` : typeof v === "number" && rule.min !== undefined && v < rule.min ? `is below ${rule.min}` : issue.text.replace(/, not [^,]*$/, "");
        return `${shown(v)} in ${file} ${why}`;
    }

    // "" or why not (shown on its row)
    function change(key: string, value: var): string {
        const why = Settings.setOverride(key, value);
        refused = why === "" ? null : {
            key: key,
            text: (why.startsWith(key + " ") ? why.slice(key.length + 1) : why).replace(/, not [^,]*$/, "")
        };
        return why;
    }

    function reset(row: var): void {
        if (!row?.key)
            return;
        Settings.resetOverride(row.key);
        if (refused?.key === row.key)
            refused = null;
    }

    function copy(row: var): void {
        if (!row?.key)
            return;
        const tree = Settings.nest(row.key, Settings.valueAt(row.key));
        lastCopy = JSON.stringify(tree);
        Quickshell.clipboardText = lastCopy;
    }

    // Selects `key`'s row, opened, and focuses its field (the gallery and tests)
    function editKey(key: string): void {
        const row = groups.reduce((all, g) => all.concat(g.rows, g.advanced), []).find(r => r.key === key);
        if (!row)
            return;
        pendingKey = key;
        openGroup(row.groupId);
        list.itemAtIndex(selected - topCount)?.edit();
    }

    function acceptEdit(): void {
        list.itemAtIndex(selected - topCount)?.accept();
    }

    function focusSearch(): void {
        search.forceActiveFocus();
    }

    function openFile(): void {
        Launch.run(["xdg-open", Settings.path], {
            id: "xdg-open",
            name: "xdg-open"
        });
    }

    function openGroup(id: string): void {
        groupId = id;
        search.setText("");
        advancedOpen = current?.advanced.some(r => r.key === pendingKey) ? id : "";
        const i = pendingKey !== "" ? results.findIndex(r => r.key === pendingKey) : 0;
        pendingKey = "";
        list.positionViewAtBeginning();
        selectAt(Math.max(0, i), false);
    }

    function foldAdvanced(open: bool): void {
        if (!current || current.advanced.length === 0)
            return;
        advancedOpen = open ? current.id : "";
    }

    function back(): void {
        if (groupId === "")
            return;
        const was = groupId;
        groupId = "";
        search.setText("");
        selectAt(Math.max(0, groups.findIndex(g => g.id === was)), false);
    }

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
        else if (row.kind === "list" && canOpen)
            openFile();
    }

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

    function stepRow(row: var, steps: int): bool {
        if (!row?.key || readOnly || Settings.schema.fileOnly.includes(row.key) || !Settings.needsMet(row.needs))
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
        change(row.key, Settings.fromShown(row.key, Steps.stepped(Settings.toShown(row.key, v), steps, row.step, Settings.toShown(row.key, rule.min) ?? -Infinity, Settings.toShown(row.key, rule.max) ?? Infinity)));
        return true;
    }

    // Its Key's step, else 1 (the settings suite wants one or the other)
    function stepOf(entry: var): real {
        return entry.step > 0 ? entry.step : 1;
    }

    // The panel's own keys, before the search field's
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
        if (event.key === Qt.Key_C && readOnly && row?.key) {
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

        glyph: root.groupId === "" ? "search" : ""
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
            name: "lock"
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
        // A key's row has two lines: the list cuts through the middle of one
        rowHeight: root.results.every(r => r.kind === "group") ? Theme.rowHeight : Theme.rowHeightTall

        HoverSelect {
            listView: list
            onPicked: index => root.selected = index + root.topCount
        }

        delegate: SettingsRow {
            width: list.width
            hoverSelects: true
            view: root
            selected: index + root.topCount === root.selected
        }
    }
}

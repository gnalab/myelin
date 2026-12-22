pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// The launcher panel: one field in three modes, its leading glyph says
// which: apps (search), calculator ("=" typed first) and command ("$" typed
// first; the character is dropped). Apps list best match first (empty
// field: by frecency); Right lists an app's actions, filtered by the text.
// The calculator shows one row whose result Enter copies; launcher.calculator
// "auto" puts a calculation typed in the app search above the apps. The
// command mode shows the command, or on an empty field the Recent commands.
// keyList below says what every key does in each mode.
ListPanel {
    id: root

    readonly property var config: Settings.values.launcher
    readonly property string query: search.text

    // The field's mode: "apps", "calc" or "run"
    property string mode: "apps"
    readonly property bool calcMode: mode === "calc" && config.calculator !== "off"
    readonly property bool runMode: mode === "run" && config.run
    // The mode in effect (one turned off while open counts as apps)
    readonly property string current: calcMode ? "calc" : runMode ? "run" : "apps"
    readonly property string calcText: calcMode ? query.trim() : ""
    readonly property string runText: runMode ? query.trim() : ""

    // The modes Tab steps through, in order; only the ones turned on
    readonly property var modes: ["apps"].concat(config.calculator !== "off" ? ["calc"] : [], config.run ? ["run"] : [])

    // The app whose actions are listed instead of the results, else null;
    // its action rows (made once, so the list keeps them while filtering);
    // the results' query and selected app, back on leaving the actions
    property var actionsOf: null
    property var actionItems: []
    property var saved: null

    readonly property var apps: current !== "apps" || actionsOf ? [] : Apps.search(query)
    // The command mode's empty field lists the commands run before, newest
    // first (the history: AppUsage)
    readonly property bool recentShown: runMode && runText === ""
    readonly property var recentRows: recentShown ? Apps.commands.map(c => ({
                    kind: "recent",
                    command: c
                })) : []
    // "auto": a calculation typed in the app search gets the top row
    readonly property bool autoCalc: current === "apps" && !actionsOf && config.calculator === "auto" && Calculator.looksLikeMath(query)

    // The row above the list, "" for none: "calc" (the calculator's
    // result), "auto" (a calculation in the app search), "run" (the command)
    readonly property string topKind: calcMode ? (calcText !== "" ? "calc" : "") : runMode ? (runText !== "" ? "run" : "") : autoCalc ? "auto" : ""
    // The top rows as rows (always the same objects)
    readonly property var topRows: ({
            calc: {
                kind: "calc"
            },
            auto: {
                kind: "auto"
            },
            run: {
                kind: "run"
            }
        })

    // What the list shows: apps (Apps' own items, no `kind`), the actions
    // matching the filter or the Recent commands
    readonly property var listRows: {
        if (actionsOf) {
            const shown = Apps.actionsMatching(actionsOf, query);
            return actionItems.filter(r => shown.includes(r.action));
        }
        return recentShown ? recentRows : apps;
    }
    // Every row Enter and the arrows reach: the top row, then the list's
    readonly property var rows: (topKind !== "" ? [topRows[topKind]] : []).concat(listRows)

    // The calculator's Shift+Enter: the row flashes, the island stays
    property bool keepAfterFlash: false

    // The keys and what they do per mode: apps, actions (missing: as in
    // apps), calc, run ("": nothing there), following the settings. The key
    // help lists the current mode's; keep it in step with the key handling
    // below (Field, ListPanel and this view's functions).
    readonly property var keyList: {
        const modeTab = config.tab === "mode";
        const nextMode = modeTab && modes.length > 1 ? "The next or previous mode" : "";
        const esc = escText;
        const newWorkspace = config.shiftEnter === "workspace";
        return [
            {
                keys: "↑ ↓ · Ctrl+J/K",
                apps: "Move the selection",
                calc: "",
                run: "Move through Recent"
            },
            {
                keys: "PgUp · PgDn",
                apps: "Move by a page",
                calc: "",
                run: "Move by a page"
            },
            {
                keys: "Enter",
                apps: "Open, then close",
                actions: "Run the action, then close",
                calc: "Copy the result, then close",
                run: "Run, then close"
            },
            {
                keys: "Shift+Enter",
                apps: newWorkspace ? "Open on a new workspace" : config.run ? "Run the text as a command" : "",
                actions: newWorkspace ? "Run the action on a new workspace" : "",
                calc: "Copy the result, keep the panel",
                run: "Run in a terminal"
            },
            {
                keys: "→ · ›",
                apps: "The app's actions",
                actions: "",
                calc: "",
                run: ""
            },
            {
                keys: "← · Backspace",
                apps: "",
                actions: "Back to the apps",
                calc: "Back to the app search",
                run: "Back to the app search"
            },
            {
                keys: "= first",
                apps: config.calculator !== "off" ? "Calculate" : "",
                actions: "",
                calc: "",
                run: ""
            },
            {
                keys: "$ first",
                apps: config.run ? "Run a command" : "",
                actions: "",
                calc: "",
                run: ""
            },
            {
                keys: "Tab · Shift+Tab",
                apps: modeTab ? nextMode : "Move the selection",
                actions: "Move the selection",
                calc: nextMode,
                run: modeTab ? nextMode : "Move the selection"
            },
            {
                keys: "Esc",
                apps: esc,
                actions: "Back to the apps",
                calc: esc,
                run: esc
            }
        ];
    }
    readonly property string helpMode: actionsOf ? "actions" : current
    // The current mode's keys, for the key help; "?" opens it in the app
    // search only
    keys: keyList.map(k => ({
                keys: k.keys,
                text: k[helpMode] ?? k.apps
            })).filter(r => r.text !== "")
    helpQuestion: helpMode === "apps"

    // The top row's look: its text, muted (no result yet, or none), and the
    // result Enter copies ("" for none)
    readonly property string calcResult: topKind === "calc" || topKind === "auto" ? Calculator.result : ""
    readonly property string topText: {
        switch (topKind) {
        case "calc":
        case "auto":
            return Calculator.result !== "" ? Calculator.result : Calculator.waiting ? "…" : Calculator.pending ? "" : Calculator.error;
        case "run":
            return runText;
        default:
            return "";
        }
    }

    function kindOf(row: var): string {
        return row.kind ?? "app";
    }

    function openActions(item: var): void {
        if (!item || kindOf(item) !== "app" || item.actions.length === 0)
            return;
        saved = {
            query: query,
            app: item
        };
        actionItems = item.actions.map(a => ({
                    kind: "action",
                    app: item,
                    action: a
                }));
        actionsOf = item;
        search.setText("");
        select(0);
    }

    // Back from the actions to the results as they were: the query and the
    // app they belong to selected
    function closeActions(): void {
        const back = saved;
        actionsOf = null;
        saved = null;
        actionItems = [];
        search.setText(back.query);
        // By id: a rescan meanwhile makes new item objects
        selectAt(Math.max(0, rows.findIndex(r => kindOf(r) === "app" && r.id === back.app.id)), false);
    }

    // Left, Backspace on the empty field, the back button: out of the actions,
    // else back to the app search
    function back(): void {
        if (actionsOf)
            closeActions();
        else
            mode = "apps";
    }

    // Enter, or with `shift` Shift+Enter, on a row. A launch comes after
    // close(): niri opens a new window on the focused monitor, and close()
    // gives the focus back to the monitor the island was opened from.
    // Shift+Enter on an app focuses an empty workspace there first. Row and
    // query still hold after close() (the view resets on the next open).
    function activate(row: var, shift: bool): void {
        if (!row)
            return;
        const kind = kindOf(row);
        if (kind === "calc" || kind === "auto") {
            if (calcResult === "" || topRow.flashing)
                return;
            // Before close(): the island still has the keyboard. The row
            // flashes, then the island closes (topRow.onFlashed), unless
            // Shift+Enter keeps it.
            Calculator.copy(calcResult);
            keepAfterFlash = shift;
            topRow.flash();
            return;
        }
        IslandState.close();
        if (kind === "run" || kind === "recent") {
            // The text as typed: one with a leading space stays out of Recent
            Apps.runCommand(kind === "run" ? query : row.command, shift);
            return;
        }
        if (shift)
            Compositor.focusEmptyWorkspace();
        if (kind === "app")
            Apps.launch(row);
        else
            Apps.launchAction(row.app, row.action);
    }

    // Shift+Enter: under launcher.shiftEnter "run" the app search runs the
    // typed text as a command; else the selected row's Shift+Enter
    function shiftActivate(): void {
        if (config.shiftEnter === "run" && current === "apps") {
            runTyped();
            return;
        }
        activate(rows[selected], true);
    }

    // The typed text as a command (not an actions filter)
    function runTyped(): void {
        if (!config.run || actionsOf || query.trim() === "")
            return;
        IslandState.close();
        Apps.runCommand(query, false);
    }

    // Tab and Shift+Tab under launcher.tab "mode": the next or previous mode,
    // keeping the text; taken even with one mode, so they never move the
    // selection. In an app's actions they move like Down/Up. Ctrl+Tab is the
    // island's.
    function ownKeys(event: var): bool {
        // A key queued behind a typed "=" or "$" acts on the switched mode
        switchOnText();
        // F1, or "?" on the empty app search: the key help
        if (helpKey(event, current === "apps" && !actionsOf && query === ""))
            return true;
        if (config.tab !== "mode" || actionsOf !== null || event.modifiers & Qt.ControlModifier)
            return false;
        if (event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab)
            return false;
        stepMode(event.key === Qt.Key_Backtab ? -1 : 1);
        return true;
    }

    function stepMode(step: int): void {
        if (modes.length < 2)
            return;
        mode = modes[(modes.indexOf(current) + step + modes.length) % modes.length];
    }

    // "=" or "$" typed (or pasted) first in the app search: that mode, the
    // character dropped. Runs via Qt.callLater: text set inside
    // onQueryChanged never reaches `query`. The mode changes first, so a
    // pasted "=$5" switches once.
    function switchOnText(): void {
        if (actionsOf || current !== "apps")
            return;
        const first = query.charAt(0);
        const next = first === "=" && config.calculator !== "off" ? "calc" : first === "$" && config.run ? "run" : "";
        if (next === "")
            return;
        mode = next;
        search.setText(query.substring(1));
    }

    function iconSource(icon: string): string {
        if (icon.startsWith("/"))
            return "file://" + icon;
        return Quickshell.iconPath(icon !== "" ? icon : "application-x-executable", "application-x-executable");
    }

    field: search
    listBox: list
    count: rows.length
    // Groups are parted by the Divider alone (no gap of the body's own)
    spacing: 0
    // The top row comes before the list's rows
    topCount: topKind !== "" ? 1 : 0
    // Esc in an app's actions goes back to the results first
    beforeCancel: () => {
        if (!root.actionsOf)
            return false;
        root.closeActions();
        return true;
    }
    wantsKeyboard: true
    onActiveChanged: {
        if (active) {
            actionsOf = null;
            actionItems = [];
            saved = null;
            hideHelp();
            mode = "apps";
            search.reset();
        }
    }
    onQueryChanged: {
        hideHelp();
        Qt.callLater(switchOnText);
    }
    onRowsChanged: {
        selected = 0;
        list.positionViewAtBeginning();
    }

    // The calculator works only while its row can show
    Binding {
        target: Calculator
        property: "expression"
        value: !root.active ? "" : root.calcMode ? root.calcText : root.autoCalc ? root.query.trim() : ""
    }

    Field {
        id: search

        underline: true
        listKeys: true
        placeholder: root.actionsOf ? "Filter actions" : root.current === "calc" ? "Calculate" : root.current === "run" ? "Run a command" : "Search apps"
        glyph: root.current === "calc" ? "equal" : root.current === "run" ? "terminal" : "search"
        glyphLit: root.current !== "apps"
        backTo: root.actionsOf ? root.actionsOf.name : ""
        backOnLeft: root.actionsOf !== null
        backOnEmpty: root.actionsOf !== null || root.current !== "apps"
        keyFilter: event => root.ownKeys(event)
        onAccepted: root.activate(root.rows[root.selected], false)
        onShiftAccepted: root.shiftActivate()
        onForward: root.openActions(root.rows[root.selected])
        onBack: root.back()
    }

    // The calculation or the command: one row over the list
    ItemRow {
        id: topRow

        visible: root.topKind !== ""
        // Muted (no result yet, or none): nothing to take, no selection fill
        selected: root.selected === 0 && !muted
        muted: root.calcResult === "" && root.topKind !== "run"
        // A command or a calculation: code, in the mono font
        mono: true
        title: root.topText
        onClicked: root.activate(root.rows[0], false)
        onFlashed: if (root.active && !root.keepAfterFlash)
            IslandState.close()

        lead: Item {
            implicitWidth: Theme.rowIconSize
            implicitHeight: Theme.rowIconSize

            Icon {
                anchors.centerIn: parent
                width: Theme.iconMedium
                height: Theme.iconMedium
                name: root.topKind === "run" ? "terminal" : "equal"
                color: topRow.ink
            }
        }

        // Copies the result, like Enter
        actions: IconButton {
            visible: root.calcResult !== ""
            icon.name: "copy"
            name: "Copy"
            onClicked: root.activate(root.rows[0], false)
        }
    }

    // Between the calculation and the apps under it
    Divider {
        visible: listLabel.visible && root.topKind !== ""
    }

    // Over the list: "Apps" under an "auto" calculation, "Recent" over the
    // commands run before
    Section {
        id: listLabel

        visible: root.listRows.length > 0 && (root.topKind === "auto" || root.recentShown)
        title: root.recentShown ? "Recent" : "Apps"
    }

    // Nothing found: no desktop entries at all, none matching the text, or
    // no action matching the filter
    EmptyState {
        readonly property bool noApps: !root.actionsOf && Apps.entries.length === 0

        visible: root.listRows.length === 0 && root.topKind === "" && root.current === "apps" && (noApps || root.query.trim() !== "")
        text: root.actionsOf ? "No actions match" : noApps ? "No apps found" : "No apps match"
        reason: noApps ? "Nothing in the applications folders" : ""
    }

    // The rows are stable objects: a row stays while the query changes and
    // only moves
    ListBox {
        id: list

        values: root.listRows
        maxRows: root.config.rows
        visible: count > 0

        HoverSelect {
            listView: list
            onPicked: index => root.selected = index + root.topCount
        }

        delegate: ItemRow {
            id: row

            required property var modelData
            required property int index

            readonly property string kind: root.kindOf(modelData)
            readonly property bool isApp: kind === "app"
            // The letters the query lights (apps only)
            readonly property var lit: isApp ? Apps.ranges(modelData.keys, root.query) : null

            width: list.width
            selected: index + root.topCount === root.selected
            title: kind === "action" ? modelData.action.name : kind === "recent" ? modelData.command : modelData.name
            titleMatches: lit ? lit.name : []
            detail: isApp ? modelData.generic : ""
            detailMatches: lit ? lit.generic : []
            // A command: code, in the mono font
            mono: kind === "recent"
            onClicked: root.activate(modelData, false)

            // The app's icon; a command the history glyph; an action row
            // none (its text starts at the row's inset)
            lead: Item {
                implicitWidth: row.kind === "action" ? 0 : Theme.rowIconSize
                implicitHeight: row.kind === "action" ? 0 : Theme.rowIconSize

                IconImage {
                    anchors.fill: parent
                    visible: row.isApp
                    asynchronous: true
                    source: row.isApp ? root.iconSource(row.modelData.icon) : ""
                }

                Icon {
                    anchors.centerIn: parent
                    visible: row.kind === "recent"
                    width: Theme.iconMedium
                    height: Theme.iconMedium
                    name: "history"
                    color: Theme.inkDim
                }
            }

            // The app's actions; Right does the same
            actions: IconButton {
                visible: row.isApp && row.modelData.actions.length > 0
                icon.name: "chevron-right"
                name: "Actions"
                onClicked: root.openActions(row.modelData)
            }
        }
    }
}

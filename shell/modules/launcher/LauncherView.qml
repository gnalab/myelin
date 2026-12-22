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

// The launcher panel: one field in three modes, apps (search), calculator ("="
// typed first) and command ("$" typed first). keyList says what every key does.
ListPanel {
    id: root

    readonly property var config: Settings.values.launcher
    readonly property string query: search.text

    property string mode: "apps"
    readonly property bool calcMode: mode === "calc" && config.calculator !== "off"
    readonly property bool runMode: mode === "run" && config.run
    // The mode in effect (one turned off while open counts as apps)
    readonly property string current: calcMode ? "calc" : runMode ? "run" : "apps"
    readonly property string calcText: calcMode ? query.trim() : ""
    readonly property string runText: runMode ? query.trim() : ""

    readonly property var modes: ["apps"].concat(config.calculator !== "off" ? ["calc"] : [], config.run ? ["run"] : [])

    // The app whose actions are listed instead of the results; its action rows
    // (made once, so filtering keeps them); the results to go back to
    property var actionsOf: null
    property var actionItems: []
    property var saved: null

    readonly property var apps: current !== "apps" || actionsOf ? [] : Apps.search(query)
    readonly property bool recentShown: runMode && runText === ""
    readonly property var recentRows: recentShown ? Apps.commands.map(c => ({
                    kind: "recent",
                    command: c
                })) : []
    readonly property bool autoCalc: current === "apps" && !actionsOf && config.calculator === "auto" && Calculator.looksLikeMath(query)

    // The row above the list: "calc", "auto" (a calculation in the app search), "run" or ""
    readonly property string topKind: calcMode ? (calcText !== "" ? "calc" : "") : runMode ? (runText !== "" ? "run" : "") : autoCalc ? "auto" : ""
    // Always the same objects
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

    readonly property var listRows: {
        if (actionsOf) {
            const shown = Apps.actionsMatching(actionsOf, query);
            return actionItems.filter(r => shown.includes(r.action));
        }
        return recentShown ? recentRows : apps;
    }
    readonly property var rows: (topKind !== "" ? [topRows[topKind]] : []).concat(listRows)

    property bool keepAfterFlash: false

    // Per mode: apps, actions (missing: as in apps), calc, run ("": nothing there).
    // Keep in step with the key handling (Field, ListPanel, this view's functions).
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
    keys: keyList.map(k => ({
                keys: k.keys,
                text: k[helpMode] ?? k.apps
            })).filter(r => r.text !== "")
    helpQuestion: helpMode === "apps"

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

    function closeActions(): void {
        const back = saved;
        actionsOf = null;
        saved = null;
        actionItems = [];
        search.setText(back.query);
        // By id: a rescan meanwhile makes new item objects
        selectAt(Math.max(0, rows.findIndex(r => kindOf(r) === "app" && r.id === back.app.id)), false);
    }

    function back(): void {
        if (actionsOf)
            closeActions();
        else
            mode = "apps";
    }

    // A launch comes after close(): niri opens a new window on the focused
    // monitor, and close() gives the focus back to the island's monitor.
    function activate(row: var, shift: bool): void {
        if (!row)
            return;
        const kind = kindOf(row);
        if (kind === "calc" || kind === "auto") {
            if (calcResult === "" || topRow.flashing)
                return;
            // Before close(): the island still has the keyboard (Wayland selection)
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

    function shiftActivate(): void {
        if (config.shiftEnter === "run" && current === "apps") {
            runTyped();
            return;
        }
        activate(rows[selected], true);
    }

    function runTyped(): void {
        if (!config.run || actionsOf || query.trim() === "")
            return;
        IslandState.close();
        Apps.runCommand(query, false);
    }

    // Tab under launcher.tab "mode": taken even with one mode, so it never moves the selection
    function ownKeys(event: var): bool {
        // A key queued behind a typed "=" or "$" acts on the switched mode
        switchOnText();
        // "=" or "$" on an empty query switches the mode before the field shows the symbol
        if (!actionsOf && current === "apps" && query === "" && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            const next = event.text === "=" && config.calculator !== "off" ? "calc" : event.text === "$" && config.run ? "run" : "";
            if (next !== "") {
                mode = next;
                return true;
            }
        }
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

    // Runs via Qt.callLater: text set inside onQueryChanged never reaches `query`.
    // The mode changes first, so a pasted "=$5" switches once.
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
    // Groups are parted by the Divider alone
    spacing: 0
    topCount: topKind !== "" ? 1 : 0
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

    ItemRow {
        id: topRow

        visible: root.topKind !== ""
        // Muted (no result yet, or none): nothing to take, no selection fill
        selected: root.selected === 0 && !muted
        muted: root.calcResult === "" && root.topKind !== "run"
        mono: true
        title: root.topText
        hoverSelects: true
        onHoveredChanged: if (hovered)
            root.selected = 0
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

        actions: IconButton {
            visible: root.calcResult !== ""
            icon.name: "copy"
            name: "Copy"
            onClicked: root.activate(root.rows[0], false)
        }
    }

    Divider {
        visible: listLabel.visible && root.topKind !== ""
    }

    Section {
        id: listLabel

        visible: root.listRows.length > 0 && (root.topKind === "auto" || root.recentShown)
        title: root.recentShown ? "Recent" : "Apps"
    }

    EmptyState {
        readonly property bool noApps: !root.actionsOf && Apps.entries.length === 0

        visible: root.listRows.length === 0 && root.topKind === "" && root.current === "apps" && (noApps || root.query.trim() !== "")
        text: root.actionsOf ? "No actions match" : noApps ? "No apps found" : "No apps match"
        reason: noApps ? "Nothing in the applications folders" : ""
    }

    // Stable row objects: a row stays while the query changes and only moves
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
            readonly property var lit: isApp ? Apps.ranges(modelData.keys, root.query) : null

            width: list.width
            hoverSelects: true
            selected: index + root.topCount === root.selected
            title: kind === "action" ? modelData.action.name : kind === "recent" ? modelData.command : modelData.name
            titleMatches: lit ? lit.name : []
            detail: isApp ? modelData.generic : ""
            detailMatches: lit ? lit.generic : []
            mono: kind === "recent"
            onClicked: root.activate(modelData, false)

            // An action row has no lead: its text starts at the row's inset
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

            actions: IconButton {
                visible: row.isApp && row.modelData.actions.length > 0
                icon.name: "chevron-right"
                name: "Actions"
                onClicked: root.openActions(row.modelData)
            }
        }
    }
}

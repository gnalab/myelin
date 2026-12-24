pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.ui.controls
import qs.island
import qs.ui.patterns
import qs.services
import qs.settings
import qs.theme

import "History.js" as History

// Notifications panel: the DnD header (its state, "On until 10:41", and a switch; under it a FoldRow of time
// buttons: "−1h" (the first notifications.dnd.steps entry subtracted, enabled only with an end, never folds),
// a "+" per step, "Until HH:MM" (notifications.dnd.morning), then ∞, never folded), the history (History.js
// order; a ListBox of per-app GroupBoxes under notifications.history.group, else a ListBox of EntryRows),
// MutedSection, Clear all. Opening marks all as seen.
// One entry is selected: the first on opening, or the one whose peek was clicked (focusId; its group
// opens). Hover selects nothing; the fill shows after a key or click (`fillShown`), and only then the
// selected entry opens (EntryRow). The selection stays on its entry while the list changes (follow()); only a
// key, a click or a peek click scrolls to it.
PanelView {
    id: root

    // Unread count (dock.badges), a pulse per arrival while the bar or a panel is open, a moon under DnD
    dockLive: ({
            icon: Notifications.dnd ? "moon" : undefined,
            count: Settings.values.dock.badges ? Notifications.unread : 0,
            pulses: root.pulses
        })
    property int pulses: 0

    readonly property var dndSteps: Settings.values.notifications.dnd.steps
    readonly property string dndMorning: Settings.values.notifications.dnd.morning
    // The DnD FoldRow's items: { text, kind ("less", "step", "morning"), minutes, enabled }
    readonly property var dndEntries: {
        const first = dndSteps[0] ?? 0;
        const out = [];
        if (first > 0)
            out.push({
                text: "−" + History.stepLabel(first).slice(1),
                kind: "less",
                minutes: first,
                enabled: Notifications.dnd && Notifications.dndUntil > 0
            });
        for (const m of dndSteps)
            out.push({
                text: History.stepLabel(m),
                kind: "step",
                minutes: m
            });
        if (dndMorning !== "")
            out.push({
                text: "Until " + dndMorning,
                kind: "morning"
            });
        return out;
    }

    function useDnd(e: var): void {
        if (e.kind === "less")
            Notifications.subtractDnd(e.minutes);
        else if (e.kind === "step")
            Notifications.addDnd(e.minutes);
        else
            Notifications.setDndUntilMorning();
    }

    Connections {
        target: Notifications

        function onArrived(): void {
            if (IslandState.rank(IslandState.mode) >= 2)
                root.pulses++;
        }
    }

    // App key -> true for groups showing all their entries
    property var openGroups: ({})
    // Closed each time the view opens
    property bool mutedOpen: false
    readonly property bool grouped: Settings.values.notifications.history.group
    readonly property bool criticalFirst: Settings.values.notifications.history.criticalFirst
    // A Box's room under its last row
    readonly property int boxInset: grouped ? Theme.rowInset : 0
    readonly property var groups: History.groups(Notifications.history, criticalFirst)
    // Shown entries, top to bottom: what Up and Down walk
    readonly property var shownEntries: History.visible(groups, openGroups, grouped, criticalFirst)
    // By id (stable across arrivals), with its index in shownEntries (follow()); "" and -1 while none
    property string selectedId: ""
    property int selectedIndex: -1
    property EntryRow selectedRow: null
    // reveal() scrolls the selected row into view until a list change or a user scroll clears this,
    // so rebuilt rows never scroll the list
    property bool revealPending: false
    // The reveal also shows Theme.scrollAhead entries past the row (moveBy)
    property bool revealAhead: false
    // Group the user just closed (setGroup); follow() reads it once
    property string closedKey: ""
    property bool fillShown: false

    keys: [
        {
            keys: "↑ ↓",
            text: "Move the selection"
        }
    ].concat(grouped ? [
        {
            keys: "→ ←",
            text: "Open or close its group"
        }
    ] : []).concat([
        {
            keys: "Enter",
            text: "Run its default action"
        },
        {
            keys: "Delete",
            text: "Dismiss it"
        },
        {
            keys: "Shift+Delete",
            text: "Clear its app"
        },
        {
            keys: "m",
            text: "Mute its app"
        }
    ])
    helpQuestion: true
    helpClosesOnly: true

    onActiveChanged: {
        if (active)
            opened();
    }
    // Created while already active (the gallery recreates its views)
    Component.onCompleted: {
        if (active)
            opened();
    }

    onShownEntriesChanged: follow()

    Connections {
        target: Notifications

        // Set by a peek click while open; opened() takes one set before
        function onFocusIdChanged(): void {
            if (root.active && Notifications.focusId !== "")
                root.takeFocusId();
        }
    }

    Keys.onPressed: event => {
        event.accepted = root.press(event);
    }

    function opened(): void {
        mutedOpen = false;
        fillShown = false;
        selectAt(0);
        if (Notifications.focusId !== "")
            takeFocusId();
        forceActiveFocus();
    }

    // Selects the focusId entry, opening its group if needed, and clears focusId
    function takeFocusId(): void {
        const id = Notifications.focusId;
        Notifications.focusId = "";
        fillShown = false;
        const g = grouped ? groups.find(x => x.entries.some(e => e.entryId === id)) : null;
        if (g && g.entries[0].entryId !== id)
            setGroup(g.key, true);
        selectId(id);
    }

    // Clamped; scrolls it into view
    function selectAt(index: int): void {
        place(index);
        revealSoon(false);
    }

    function moveBy(delta: int): void {
        place(selectedIndex + delta);
        revealSoon(true);
    }

    // selectAt() without moving the list
    function place(index: int): void {
        const list = shownEntries;
        if (list.length === 0) {
            selectedId = "";
            selectedIndex = -1;
            return;
        }
        selectedIndex = Math.max(0, Math.min(list.length - 1, index));
        selectedId = list[selectedIndex].entryId;
    }

    function selectId(id: string): void {
        const i = shownEntries.findIndex(e => e.entryId === id);
        if (i >= 0)
            selectAt(i);
    }

    // Keeps the selection on its entry without scrolling. Hidden in a group the user closed: the
    // group's first. Hidden by an arrival in its closed group: the group opens. Gone: the entry now at
    // its index (clamped).
    function follow(): void {
        revealPending = false;
        const closed = closedKey;
        closedKey = "";
        const i = shownEntries.findIndex(e => e.entryId === selectedId);
        if (i >= 0) {
            selectedIndex = i;
            return;
        }
        const g = groups.find(x => x.entries.some(e => e.entryId === selectedId));
        // Deferred: follow() runs inside the shownEntries update, which reads openGroups (binding loop)
        if (g && g.key !== closed)
            Qt.callLater(root.setGroup, g.key, true);
        else if (g)
            place(shownEntries.findIndex(e => e.entryId === g.entries[0].entryId));
        else
            place(selectedIndex);
    }

    function revealSoon(ahead: bool): void {
        revealPending = true;
        revealAhead = ahead;
        Qt.callLater(reveal);
    }

    // The list shown: GroupBoxes or EntryRows
    readonly property ListBox list: grouped ? cards : entries

    // While revealPending, the whole entry in the list's view, then the body's (the first: both at their
    // top; grouped: with the box padding below; revealAhead: plus Theme.scrollAhead rows). An entry the list
    // made no row for yet: the list goes to its item first, and the row, once made, reports itself
    // (rowSelected). Called again when the row moves or grows.
    function reveal(): void {
        if (!revealPending || !active || selectedIndex < 0)
            return;
        if (selectedIndex === 0) {
            list.positionViewAtBeginning();
            bodyScroll.flick.contentY = 0;
            return;
        }
        const r = selectedRow;
        if (r === null || r.entry.entryId !== selectedId) {
            const at = grouped ? groups.findIndex(g => g.entries.some(e => e.entryId === selectedId)) : selectedIndex;
            if (at >= 0)
                list.positionViewAtIndex(at, ListView.Contain);
            return;
        }
        list.revealItem(r, revealAhead ? list.ahead : 0, boxInset);
    }

    function rowSelected(r: EntryRow): void {
        selectedRow = r;
        Qt.callLater(reveal);
    }

    function toggleGroup(key: string): void {
        setGroup(key, openGroups[key] !== true);
    }

    function setGroup(key: string, open: bool): void {
        if (!open && openGroups[key] === true)
            closedKey = key;
        const next = Object.assign({}, openGroups);
        next[key] = open;
        openGroups = next;
    }

    // Only for a group of more than one entry
    function openGroupOf(e: var, open: bool): void {
        if (!grouped || e === null)
            return;
        const g = groups.find(x => x.key === e.appKey);
        if (g && g.entries.length > 1)
            setGroup(g.key, open);
    }

    // The default action, else the state of the matching notifications.clickOpens rule
    function activate(e: var): void {
        if (Notifications.invoke(e, "default"))
            return;
        const target = Notifications.clickTarget(e);
        if (target !== "")
            IslandState.open(target);
    }

    // A click (not on a link or button) selects; it acts on the selected one with its fill shown, or
    // at once under history.click "action"
    function clicked(e: var): void {
        const acts = (fillShown && e.entryId === selectedId) || Settings.values.notifications.history.click === "action";
        fillShown = true;
        selectId(e.entryId);
        if (acts)
            activate(e);
    }

    // Handled keys show the fill and reveal the selection; unhandled ones go on to the island
    function press(event: var): bool {
        if (helpKey(event))
            return true;
        revealAhead = false;
        const handled = handleKey(event);
        if (handled) {
            fillShown = true;
            revealSoon(revealAhead);
        }
        return handled;
    }

    function handleKey(event: var): bool {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return false;
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        const e = shownEntries[selectedIndex] ?? null;
        switch (event.key) {
        case Qt.Key_Up:
        case Qt.Key_Down:
            // With the fill hidden the first press only shows it
            if (fillShown)
                moveBy(event.key === Qt.Key_Up ? -1 : 1);
            return true;
        case Qt.Key_Right:
        case Qt.Key_Left:
            openGroupOf(e, event.key === Qt.Key_Right);
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (e !== null)
                activate(e);
            return true;
        case Qt.Key_Delete:
            if (e !== null && shift)
                Notifications.dismissGroup(e.appKey);
            else if (e !== null)
                Notifications.dismiss(e);
            return true;
        case Qt.Key_M:
            if (shift)
                return false;
            if (e !== null)
                Notifications.muteApp(e.appKey);
            return true;
        }
        return false;
    }

    function toggleMuted(): void {
        mutedOpen = !mutedOpen;
    }

    Connections {
        target: root.bodyScroll.flick

        function onMovementStarted(): void {
            root.revealPending = false;
        }
    }

    Connections {
        target: root.list

        function onMovementStarted(): void {
            root.revealPending = false;
        }
    }

    header: PanelHeader {
        objectName: "dnd"
        title: "Do not disturb"
        status: History.dndText(Notifications.dnd, Notifications.dndUntil, Clock.now)

        trailing: Switch {
            name: "Do not disturb"
            checked: Notifications.dnd
            onClicked: Notifications.toggleDnd()
        }

        // ∞ ends where the switch ends
        ButtonLine {
            FoldRow {
                id: dndStepRow

                objectName: "dnd-steps"
                Layout.fillWidth: true
                menuHost: IslandState
                items: root.dndEntries
                keep: root.dndEntries.filter(e => e.kind === "less")
                delegate: Button {
                    property var modelData

                    enabled: modelData?.enabled !== false
                    text: modelData?.text ?? ""
                    onClicked: dndStepRow.picked(modelData)
                }
                onPicked: e => root.useDnd(e)
            }

            Button {
                objectName: "dnd-forever"
                kind: Notifications.dnd && Notifications.dndUntil <= 0 ? "primary" : "secondary"
                text: "∞"
                onClicked: Notifications.setDnd(true, 0)
            }
        }
    }

    footer: PanelFooter {
        visible: Notifications.history.length > 0
        count: Notifications.history.length + (Notifications.history.length === 1 ? " notification" : " notifications")

        actions: Button {
            text: "Clear all"
            onClicked: Notifications.clear()
        }
    }

    // Two of the list's entries tall
    EmptyState {
        standsFor: root.list
        visible: Notifications.history.length === 0
        text: "Nothing new"
    }

    ListBox {
        id: entries

        visible: !root.grouped && Notifications.history.length > 0
        lines: 2
        values: root.grouped ? [] : root.shownEntries

        delegate: EntryRow {
            required property NotificationEntry modelData

            width: entries.width
            entry: modelData
            view: root
            showApp: true
        }
    }

    // A group by its app key: the delegate stays while the group's entries change
    ListBox {
        id: cards

        visible: root.grouped && Notifications.history.length > 0
        kind: "boxes"
        lines: 2
        values: root.grouped ? root.groups.map(g => g.key) : []

        delegate: GroupBox {
            required property string modelData

            width: cards.width
            group: root.groups.find(g => g.key === modelData) ?? {
                key: modelData,
                appName: "",
                appIcon: "",
                entries: []
            }
            view: root
        }
    }

    MutedSection {
        view: root
    }
}

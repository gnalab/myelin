pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme

import "History.js" as History

// Notifications panel: DndHeader on top, the history (History.js order; grouped per app in
// GroupBoxes under notifications.history.group, else one list of EntryRows), MutedSection, and a
// Clear all footer. Opening it marks all as seen (NotificationSource).
//
// One entry is selected: the first on opening, or the one whose peek was clicked
// (Notifications.focusId; its group opens). Hover selects nothing. The selection fill shows once a
// key or a click on an entry came (`fillShown`). The selection stays on its entry while the list
// changes (see follow()); only a key, a click or a peek click scrolls to it. Keys: see `keys` and
// handleKey(); F1 or "?" shows them. Esc and other keys go on to the island.
PanelView {
    id: root

    // Dock bell: unread count (dock.badges), a pulse per arrival while the bar or a panel is
    // open, a moon during Do not disturb
    dockLive: ({
            icon: Notifications.dnd ? "moon" : undefined,
            count: Settings.values.dock.badges ? Notifications.unread : 0,
            pulses: root.pulses
        })
    property int pulses: 0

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
    // Padding under the last row of a box
    readonly property int boxInset: grouped ? Theme.groupPadding : 0
    // [{ key, appName, appIcon, entries }]
    readonly property var groups: History.groups(Notifications.history, criticalFirst)
    // Shown entries, top to bottom: what Up and Down walk
    readonly property var shownEntries: History.visible(groups, openGroups, grouped, criticalFirst)
    // The selection by id (stable across arrivals) and its index in shownEntries, kept in step
    // by follow(); "" and -1 while none is shown
    property string selectedId: ""
    property int selectedIndex: -1
    property Item selectedRow: null
    // reveal() scrolls the selected row into view until a list change or a user scroll clears
    // this, so rebuilt rows never scroll the list
    property bool revealPending: false
    // The reveal also shows Theme.scrollAhead entries past the row (moveBy)
    property bool revealAhead: false
    // Group the user just closed (setGroup); follow() reads it once
    property string closedKey: ""
    property bool fillShown: false

    // For the key help; press() implements them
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
        hideHelp();
        mutedOpen = false;
        fillShown = false;
        selectAt(0);
        if (Notifications.focusId !== "")
            takeFocusId();
        forceActiveFocus();
    }

    // Selects the entry Notifications.focusId names, opening its group if needed, and clears it
    function takeFocusId(): void {
        const id = Notifications.focusId;
        Notifications.focusId = "";
        fillShown = false;
        const g = grouped ? groups.find(x => x.entries.some(e => e.entryId === id)) : null;
        if (g && g.entries[0].entryId !== id)
            setGroup(g.key, true);
        selectId(id);
    }

    // Selects shownEntries[index] (clamped) and scrolls it into view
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

    // Keeps the selection on its entry when shownEntries changes, without scrolling. Hidden in a
    // group the user closed: the group's first. Hidden by an arrival in its closed group: the group
    // opens. Gone: the entry now at its index (clamped).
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
        // Deferred: follow() runs inside the shownEntries update, which reads openGroups; writing
        // it here would be a binding loop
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

    // While revealPending: scrolls the selected row into view (the first: to the top; grouped:
    // with the box padding below; revealAhead: plus Theme.scrollAhead tall rows). Called again
    // when the row moves or grows.
    function reveal(): void {
        const r = selectedRow;
        const f = bodyScroll.flick;
        if (!revealPending || r === null || !active)
            return;
        if (selectedIndex <= 0) {
            f.contentY = 0;
            return;
        }
        const top = r.mapToItem(f.contentItem, 0, 0).y;
        f.contentY = Reveal.span(f.contentY, f.height, f.contentHeight, f.originY, top, top + r.height + boxInset, revealAhead ? Theme.scrollAhead * Theme.rowHeightTall : 0);
    }

    function rowSelected(r: Item): void {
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

    // Opens or closes the group of `e` when it has more than one entry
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

    // A click on an entry (not a link or button) selects it; it acts on the selected one with its
    // fill shown, or at once with history.click "action"
    function clicked(e: var): void {
        const acts = (fillShown && e.entryId === selectedId) || Settings.values.notifications.history.click === "action";
        fillShown = true;
        selectId(e.entryId);
        if (acts)
            activate(e);
    }

    // Handled keys show the fill and reveal the selection; with the key help open any key only
    // closes it. Unhandled keys go on to the island.
    function press(event: var): bool {
        const helpWasOpen = helpShown;
        if (helpKey(event, true) || helpWasOpen)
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

    header: DndHeader {}

    footer: PanelFooter {
        visible: Notifications.history.length > 0
        count: Notifications.history.length + (Notifications.history.length === 1 ? " notification" : " notifications")

        actions: Button {
            text: "Clear all"
            onClicked: Notifications.clear()
        }
    }

    // The groups and the flat list have their own gaps
    spacing: 0

    EmptyState {
        visible: Notifications.history.length === 0
        text: "Nothing new"
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: !root.grouped
        spacing: Theme.rowGap

        Repeater {
            model: root.grouped ? [] : root.shownEntries

            EntryRow {
                required property NotificationEntry modelData

                entry: modelData
                view: root
                showApp: true
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: root.grouped
        spacing: Theme.groupGap

        Repeater {
            model: root.grouped ? root.groups : []

            GroupBox {
                required property var modelData

                group: modelData
                view: root
            }
        }
    }

    MutedSection {
        view: root
    }
}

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

// Notifications: Do not disturb, the history and the muted apps (design
// "System"). Do not disturb is the header (DndHeader: its state, its switch,
// its time buttons), Clear all the footer (PanelFooter: one click, nothing
// asks first; the count of entries at its end; none while the history is
// empty). While it is on the dock's bell shows a moon (its count stays). The
// history goes newest first (History.js; with
// notifications.history.criticalFirst critical ones first), grouped by app
// (notifications.history.group): each app a GroupBox, closed it shows its
// newest entry. An entry is a row (EntryRow). Not grouped: one list of rows,
// the app's name before each summary. The muted apps follow under a Divider
// (MutedSection), a Section that opens their list with Unmute. Past the
// panel's maximum the body scrolls under the header and above the footer.
// Opening this view marks all as seen (NotificationSource).
//
// One entry is selected: the first on opening, or the one whose peek was
// clicked (Notifications.focusId; its group opens); the pointer selects
// nothing by passing. The selected entry has four lines of the body and,
// while the app's notification lives, its actions as buttons; the selection
// fill only once a key or a click on an entry came (`fillShown`).
// Up/Down move over the entries shown (stopping at the ends; the first one
// while the fill is hidden only shows it), Right/Left open or close the
// selected entry's group (closing selects its first), Enter runs the
// default action (without one: the state its notifications.clickOpens rule
// names, else nothing), Delete dismisses it, Shift+Delete clears its app, m
// mutes its app (notifications.muted, in overrides.json; nothing while
// Notifications.muteBlocked). A click on an entry selects it, a click on the
// selected one acts as Enter once its fill shows (without it the click only
// shows it; notifications.history.click "action": the first click acts); a
// click on a link in its text only opens the link. The selection stays on
// its entry while others come and go (an arrival that would hide it in its
// closed group opens the group); one dismissed passes it to the next entry
// (the last: the one before), a group the user closes to the group's first.
// Only a key, a click or a peek click scrolls the body to the selection.
// F1 or "?" shows the keys (PanelView's key help, from `keys`); any key
// closes it.
// Esc and the rest go on to the island. No text field: the view takes the
// focus inside the island's focus scope while it is active.
PanelView {
    id: root

    // The dock's bell: the unread count (dock.badges), pulsing once for each
    // notification that arrives while the bar or a panel is open; a moon in
    // its place during Do not disturb
    dockLive: ({
            path: Notifications.dnd ? Icons.moon : undefined,
            count: Settings.values.dock.badges ? Notifications.unread : 0,
            pulses: root.pulses
        })
    // Notifications that arrived while the bar or a panel was open
    property int pulses: 0

    Connections {
        target: Notifications

        function onArrived(): void {
            if (IslandState.rank(IslandState.mode) >= 2)
                root.pulses++;
        }
    }

    // Groups opened to show all their entries, by app key
    property var openGroups: ({})
    // The muted apps' list is open; closed each time the view opens
    property bool mutedOpen: false
    readonly property bool grouped: Settings.values.notifications.history.group
    readonly property bool criticalFirst: Settings.values.notifications.history.criticalFirst
    // Under the last row of a box, its padding
    readonly property int boxInset: grouped ? Theme.groupPadding : 0
    // [{ key, appName, appIcon, entries }]
    readonly property var groups: History.groups(Notifications.history, criticalFirst)
    // The entries shown, top to bottom: what Up and Down walk
    readonly property var shownEntries: History.visible(groups, openGroups, grouped, criticalFirst)
    // The selected entry's id (new entries move it, the id stays) and its
    // index in shownEntries; "" and -1 while none is shown. follow() keeps
    // the index in step.
    property string selectedId: ""
    property int selectedIndex: -1
    // The selected entry's row, for reveal()
    property Item selectedRow: null
    // A key, a click or a peek chose the selection: reveal() brings its row
    // into view (also once it has grown). A change of the list (arrivals,
    // dismissals, a group opened or closed) or the user scrolling ends it,
    // so rows made anew never scroll the list.
    property bool revealPending: false
    // That reveal also shows Theme.scrollAhead entries past the row (a move
    // key, moveBy)
    property bool revealAhead: false
    // The group the user just closed (setGroup); follow() reads it once
    property string closedKey: ""
    // The selected entry shows the selection fill: false on opening and
    // after a peek click, true once a key or a click on an entry came
    property bool fillShown: false

    // The keys and what they do; the key help lists them. Read with press()
    // below, which it describes.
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
    // Made while already active (the gallery remakes its views)
    Component.onCompleted: {
        if (active)
            opened();
    }

    onShownEntriesChanged: follow()

    Connections {
        target: Notifications

        // A peek click sets it once this view is open (after
        // openPeekTarget); opened() takes one set before
        function onFocusIdChanged(): void {
            if (root.active && Notifications.focusId !== "")
                root.takeFocusId();
        }
    }

    Keys.onPressed: event => {
        event.accepted = root.press(event);
    }

    // Opening: help and muted list closed, the first entry selected (the
    // list at the top) or the one a peek click asked for, the keyboard here
    function opened(): void {
        hideHelp();
        mutedOpen = false;
        fillShown = false;
        selectAt(0);
        if (Notifications.focusId !== "")
            takeFocusId();
        forceActiveFocus();
    }

    // Selects the entry Notifications.focusId names (opening its group when
    // closed hides it) and clears it
    function takeFocusId(): void {
        const id = Notifications.focusId;
        Notifications.focusId = "";
        fillShown = false;
        const g = grouped ? groups.find(x => x.entries.some(e => e.entryId === id)) : null;
        if (g && g.entries[0].entryId !== id)
            setGroup(g.key, true);
        selectId(id);
    }

    // Selects the entry at `index` in shownEntries (kept within the ends)
    // and brings it into view
    function selectAt(index: int): void {
        place(index);
        revealSoon(false);
    }

    // Up or Down: the selection `delta` entries on, brought into view with
    // the entries past it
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

    // The shown entries changed: the selection stays on its entry. Hidden in
    // a group the user closed it goes to the group's first; hidden because
    // another entry came first in its closed group, that group opens. Gone,
    // it goes to the entry now at its place (the last one when it was the
    // last). The list stays where it is.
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
        // Opened after this change signal: follow() runs inside the update
        // of shownEntries, which reads openGroups, so writing it here would
        // re-enter that binding (a binding loop); the next follow() then
        // finds the entry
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

    // The selected row in view (the first one with the body's top above
    // it; grouped, with the box's padding under it, so the last one of a box
    // shows the box's bottom; revealAhead: with Theme.scrollAhead two-line
    // rows past it), while revealPending; called again whenever that row
    // moves or grows (the layout places it after the selection changed)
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

    // A row became the selected one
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

    // Right (`open`) or Left on entry `e`: opens or closes its group when it
    // has more than one entry (follow() moves a selection a closed group
    // hides to its first)
    function openGroupOf(e: var, open: bool): void {
        if (!grouped || e === null)
            return;
        const g = groups.find(x => x.key === e.appKey);
        if (g && g.entries.length > 1)
            setGroup(g.key, open);
    }

    // Enter, or a click that acts: the default action; without one the state
    // the entry's notifications.clickOpens rule names, else nothing
    function activate(e: var): void {
        if (Notifications.invoke(e, "default"))
            return;
        const target = Notifications.clickTarget(e);
        if (target !== "")
            IslandState.open(target);
    }

    // A click on an entry (not on a link or a button): selects it; acts on
    // the selected one once its fill shows (a click on it without the fill
    // only shows it), or at once with history.click "action"
    function clicked(e: var): void {
        const acts = (fillShown && e.entryId === selectedId) || Settings.values.notifications.history.click === "action";
        fillShown = true;
        selectId(e.entryId);
        if (acts)
            activate(e);
    }

    // The view's keys (`keys`), each bringing the selection into view and
    // showing its fill; the rest goes on to the island. With the key help
    // open any key only closes it.
    function press(event: var): bool {
        const helpWasOpen = helpShown;
        if (helpKey(event, true) || helpWasOpen)
            return true;
        // Only a move (moveBy) shows the entries past the selection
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
            // The fill hidden: this one only shows it (press())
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

    // The user scrolling ends a reveal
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

    // The groups and the flat list bring their own gaps
    spacing: 0

    EmptyState {
        visible: Notifications.history.length === 0
        text: "Nothing new"
    }

    // Not grouped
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

    // A box per app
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

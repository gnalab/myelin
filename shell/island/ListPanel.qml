pragma ComponentBehavior: Bound

import QtQuick

import qs.controls
import qs.patterns
import qs.services
import qs.theme

// A panel with a search field over one list of rows: the keys that move the
// selection (the list scrolls ahead of it) and Esc on the field. The view
// declares the field (`field`, a Field with `listKeys`), which is the
// panel's header, and the list (`listBox`, a ListBox), the body's one list
// (PanelView's bodyList: it takes the room the rest of the body leaves), says
// how many rows the keys reach (`count`) and reads `selected`. `topCount`
// rows the view shows over the list come first in `selected`; the list's
// rows follow them.
PanelView {
    id: root

    header: field
    bodyList: listBox

    property Field field: null
    property ListBox listBox: null
    // The selected row: 0 to count - 1, the rows above the list first
    property int selected: 0
    // The rows Enter and the move keys reach
    property int count: 0
    // Rows shown above the list that the keys reach before it
    property int topCount: 0
    // true: the view brings the selection into view itself (a row that
    // grows when selected is measured only after it opened), not select()
    property bool revealLater: false
    // Esc on the field (island.escape): "clear" empties it first, "close"
    // closes at once
    readonly property string escRule: Settings.values.island.escape
    // Called on Esc before the rule above; returns true when it took the key
    // (null: never)
    property var beforeCancel: null

    readonly property bool escClears: escRule === "clear"
    // What Esc does, for the key help
    readonly property string escText: escClears ? "Clear the field; close when empty" : "Close"

    // select() moved the selection (a key or a call, not a refresh)
    signal selectedByKeys(int index)

    // Esc on `field`: its text goes, or on an empty field (escRule "close":
    // always) the island closes
    function clearOrClose(field: var): void {
        if (escClears && field.text !== "")
            field.setText("");
        else
            IslandState.close();
    }

    // A move key: Up/Down (`wraps`) go round from the last row to the first
    // and back; the other keys stop at the ends (select clamps)
    function move(delta: int, wraps: bool): void {
        if (count > 0)
            select(wraps ? ((selected + delta) % count + count) % count : selected + delta);
    }

    function select(index: int): void {
        selectAt(index, true);
    }

    // select() without the rows ahead: the selection put back, not moved
    function selectAt(index: int, ahead: bool): void {
        if (count === 0)
            return;
        selected = Math.max(0, Math.min(count - 1, index));
        selectedByKeys(selected);
        if (!revealLater)
            reveal(ahead);
    }

    // The selected list row in view (a row above the list always is);
    // `ahead`: with the rows past it a move key shows (ListBox.reveal), so
    // a row above the list brings the list's first row
    function reveal(ahead: bool): void {
        if (count === 0)
            return;
        if (selected >= topCount)
            listBox.reveal(selected - topCount, ahead);
        else if (ahead)
            listBox.reveal(0, false);
    }

    // Rows that fit the list's height, for PageUp/PageDown
    function pageRows(): int {
        const row = listBox.itemAtIndex(Math.max(0, selected - topCount));
        const h = row ? row.height + listBox.spacing : Theme.rowHeight;
        return Math.max(1, Math.floor(listBox.height / h));
    }

    function page(delta: int): void {
        select(selected + delta * pageRows());
    }

    function cancel(): void {
        if (beforeCancel && beforeCancel())
            return;
        clearOrClose(field);
    }

    Connections {
        target: root.field

        function onMoved(delta: int, wraps: bool): void {
            root.move(delta, wraps);
        }
        function onPaged(delta: int): void {
            root.page(delta);
        }
        function onCancelled(): void {
            root.cancel();
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick

import qs.ui.controls
import qs.ui.patterns
import qs.settings
import qs.theme

// A panel with a search field (`field`, its header's part) over one list (`listBox`): the move keys (the list
// scrolls ahead of the selection) and Esc on the field. The view sets `count` and reads `selected`;
// `topCount` rows shown over the list come first in `selected`.
PanelView {
    id: root

    header: PanelHeader {
        parts: root.field !== null ? [root.field] : []
    }

    property Field field: null
    property ListBox listBox: null
    // 0 to count - 1, the rows above the list first
    property int selected: 0
    property int count: 0
    property int topCount: 0
    // The view reveals the selection itself (a row that grows when selected is measured only after it opened)
    property bool revealLater: false
    // island.escape: "clear" empties the field first, "close" closes at once
    readonly property string escRule: Settings.values.island.escape
    // Called on Esc first; true when it took the key (null: never)
    property var beforeCancel: null

    readonly property bool escClears: escRule === "clear"
    // For the key help
    readonly property string escText: escClears ? "Clear the field; close when empty" : "Close"

    // A key or a call, not a refresh
    signal selectedByKeys(int index)

    function clearOrClose(field: var): void {
        if (escClears && field.text !== "")
            field.setText("");
        else
            IslandState.close();
    }

    // `wraps` (Up/Down) goes round; the other keys stop at the ends
    function move(delta: int, wraps: bool): void {
        if (count > 0)
            select(wraps ? ((selected + delta) % count + count) % count : selected + delta);
    }

    function select(index: int): void {
        selectAt(index, true);
    }

    // Without the rows ahead: the selection put back, not moved
    function selectAt(index: int, ahead: bool): void {
        if (count === 0)
            return;
        selected = Math.max(0, Math.min(count - 1, index));
        selectedByKeys(selected);
        if (!revealLater)
            reveal(ahead);
    }

    // `ahead`: with the rows past it a move key shows (ListBox.reveal); a row above the list brings the
    // list's first row
    function reveal(ahead: bool): void {
        if (count === 0)
            return;
        if (selected >= topCount)
            listBox.reveal(selected - topCount, ahead);
        else if (ahead)
            listBox.reveal(0, false);
    }

    // For PageUp/PageDown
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

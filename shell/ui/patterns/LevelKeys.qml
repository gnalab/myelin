pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.lib

// A section's level keys, as its focusTarget, around its levels (a LevelRow, a ListBox of them and the
// EmptyState in its place), stacked with no gap: Up/Down move between levels, Left/Right step the focused
// one (none: the first), Enter types its value. take() holds the keys with no level focused.
FocusScope {
    id: root

    default property alias content: column.data
    // Top to bottom, a function: a list's rows are made as it lays them out
    property var rows: () => []
    // take() gave it the keys: the scope's focus is no Tab coming in until the keys go elsewhere in the
    // window (a window refocus gives the scope its focus again)
    property bool quiet: false
    // take()'s row: the keys act on it in the first's place
    property Item home: null

    Layout.fillWidth: true
    implicitHeight: column.implicitHeight

    function stops(): var {
        return rows().filter(r => r !== null && r.visible && r.control !== null && r.control.visible);
    }

    // `row` (null: the first) is the one the keys act on first. Every row's control lets go, hidden ones
    // too: the panel is still hidden when it opens, and a control that kept its focus would take it back.
    function take(row: Item): void {
        for (const r of rows()) {
            if (r !== null && r.control !== null)
                r.control.focus = false;
        }
        home = row;
        quiet = true;
        forceActiveFocus();
    }

    // While no level has the focus: take()'s row, else the first
    function first(list: var): int {
        return Math.max(0, list.indexOf(home));
    }

    // To the first when none has it
    function moveFocus(delta: int): void {
        const list = stops();
        const at = RowFocus.focused(list.map(r => r.control));
        if (list.length === 0)
            return;
        list[at < 0 ? first(list) : RowFocus.next(at, delta, list.length)].control.forceActiveFocus(Qt.TabFocusReason);
    }

    // Left/Right no focused control took: with none focused, the first level takes focus and step
    function stepFirst(dir: int): void {
        const list = stops();
        if (list.length === 0 || RowFocus.focused(list.map(r => r.control)) >= 0)
            return;
        const c = list[first(list)].control;
        c.forceActiveFocus(Qt.TabFocusReason);
        c.stepBy(dir);
    }

    function edit(): void {
        const list = stops();
        const at = RowFocus.focused(list.map(r => r.control));
        if (list.length > 0)
            list[at < 0 ? first(list) : at].edit();
    }

    // Tab coming in lands on the scope: the first level takes the focus. Focus on an item inside (a value
    // field, a clicked control) stays there.
    onActiveFocusChanged: {
        if (!activeFocus && Window.activeFocusItem !== null) {
            quiet = false;
            home = null;
        }
        if (!activeFocus || quiet)
            return;
        Qt.callLater(() => {
            if (!root.activeFocus || root.Window.activeFocusItem !== root)
                return;
            const list = root.stops().map(r => r.control);
            if (list.length > 0)
                list[0].forceActiveFocus(Qt.TabFocusReason);
        });
    }

    Keys.onUpPressed: moveFocus(-1)
    Keys.onDownPressed: moveFocus(1)
    Keys.onLeftPressed: stepFirst(-1)
    Keys.onRightPressed: stepFirst(1)
    Keys.onReturnPressed: edit()
    Keys.onEnterPressed: edit()

    ColumnLayout {
        id: column

        width: root.width
        spacing: 0
    }
}

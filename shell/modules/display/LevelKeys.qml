pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.lib
import qs.services

// The keys of a section's levels (KeyboardSection, DisplaySection), as the
// section's focusTarget: Up and Down move the focus between the levels'
// controls; Left and Right step the focused one (none focused: the first
// takes the focus and the step); Enter types the focused level's value
// (none: the first's). Tab coming in focuses the first level; take() (the
// panel opening on this section) holds the keys with no level focused, its
// row acting as the first until a level takes the focus.
FocusScope {
    id: root

    // The rows (LevelRows) top to bottom, as a function: a list's rows are
    // made as it lays them out
    property var rows: () => []
    // A level's step for the keys and the wheel (display.step, a level)
    readonly property real step: Settings.values.display.step / 100
    // take() gave it the keys: the scope's focus is no Tab coming in until
    // the keys go elsewhere in the window (a window refocus gives the scope
    // its focus again)
    property bool quiet: false
    // The row take() named: the keys above act on it in the first's place
    property Item home: null

    Layout.fillWidth: true

    // The rows' controls the keys move between, top to bottom
    function stops(): var {
        return rows().filter(r => r !== null && r.visible && r.control !== null && r.control.visible);
    }

    // The keys, no level focused; `row` (one of the rows, or null: the
    // first) the one they act on first. Every row's control lets go, hidden
    // ones too: the panel is still hidden when it opens, and a control that
    // kept its focus from the last time would take it back with the scope.
    function take(row: Item): void {
        for (const r of rows()) {
            if (r !== null && r.control !== null)
                r.control.focus = false;
        }
        home = row;
        quiet = true;
        forceActiveFocus();
    }

    // The stop the keys act on while no level has the focus: take()'s row,
    // else the first
    function first(list: var): int {
        return Math.max(0, list.indexOf(home));
    }

    // Up and Down: the focus `delta` levels on (to the first when none has it)
    function moveFocus(delta: int): void {
        const list = stops();
        const at = RowFocus.focused(list.map(r => r.control));
        if (list.length === 0)
            return;
        list[at < 0 ? first(list) : RowFocus.next(at, delta, list.length)].control.forceActiveFocus(Qt.TabFocusReason);
    }

    // Left and Right that no focused control took: with none focused, the
    // first level takes the focus and the step
    function stepFirst(dir: int): void {
        const list = stops();
        if (list.length === 0 || RowFocus.focused(list.map(r => r.control)) >= 0)
            return;
        const c = list[first(list)].control;
        c.forceActiveFocus(Qt.TabFocusReason);
        c.stepBy(dir);
    }

    // Enter: the focused level's value (else the first's) for typing
    function edit(): void {
        const list = stops();
        const at = RowFocus.focused(list.map(r => r.control));
        if (list.length > 0)
            list[at < 0 ? first(list) : at].edit();
    }

    // Tab coming in lands on the scope itself: the first level takes the
    // focus. Focus going to an item inside (a value field opened for
    // typing, a clicked control) stays there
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
}

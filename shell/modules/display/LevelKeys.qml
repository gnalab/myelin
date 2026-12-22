pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.lib
import qs.services

// The keys of a section's levels (KeyboardSection, DisplaySection): the
// section's focusTarget, holding the keys while no level has them. Up and
// Down move the keyboard focus between the levels' controls (from the
// first); Left and Right step the focused one by its step (with none
// focused, the first one takes the focus and the step); Enter types the
// focused level's value (none focused: the first's; LevelRow.edit()).
// Tab coming in from another section focuses the first level, its focus
// ring showing; take() (the panel opening on this section) takes the keys
// with no level focused, a given row in the first's place for the keys
// above until a level takes the focus or the keys go.
FocusScope {
    id: root

    // The rows (LevelRows) top to bottom, as a function: a list's rows are
    // made as it lays them out
    property var rows: () => []
    // A level's step for the keys and the wheel (display.step, a level)
    readonly property real step: Settings.values.display.step / 100
    // take() gave it the keys, no level focused: the scope taking the focus
    // is no Tab coming in until the keys go elsewhere in the window (the
    // window losing the keys and getting them back gives the scope its
    // focus again)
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

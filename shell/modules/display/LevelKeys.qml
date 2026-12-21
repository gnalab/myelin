import QtQuick
import QtQuick.Layouts

import qs.lib

// The keys of a section's levels (KeyboardSection, DisplaySection): the
// section's focusTarget, holding the keys while no level has them. Up and
// Down move the keyboard focus between the levels' controls (from the
// first); Left and Right step the focused one by its step (with none
// focused, the first one takes the focus and the step); Enter types the
// focused level's value (none focused: the first's; LevelRow.edit()).
// Tab coming in from another section focuses the first level, its focus
// ring showing; take() (the panel opening on this section) takes the keys
// with no level focused.
FocusScope {
    id: root

    // The rows (LevelRows) top to bottom, as a function: a list's rows are
    // made as it lays them out
    property var rows: () => []
    // take() is giving it the keys: no level focused
    property bool quiet: false

    Layout.fillWidth: true

    // The rows' controls the keys move between, top to bottom
    function stops(): var {
        return rows().filter(r => r !== null && r.visible && r.control !== null && r.control.visible);
    }

    // The keys, no level focused
    function take(): void {
        for (const r of stops())
            r.control.focus = false;
        quiet = true;
        forceActiveFocus();
        quiet = false;
    }

    // Up and Down: the focus `delta` levels on (to the first when none has it)
    function moveFocus(delta: int): void {
        const list = stops().map(r => r.control);
        if (list.length === 0)
            return;
        list[RowFocus.next(RowFocus.focused(list), delta, list.length)].forceActiveFocus(Qt.TabFocusReason);
    }

    // Left and Right that no focused control took: with none focused, the
    // first level takes the focus and the step
    function stepFirst(dir: int): void {
        const list = stops().map(r => r.control);
        if (list.length === 0 || RowFocus.focused(list) >= 0)
            return;
        list[0].forceActiveFocus(Qt.TabFocusReason);
        list[0].stepBy(dir);
    }

    // Enter: the focused level's value (else the first's) for typing
    function edit(): void {
        const list = stops();
        const at = RowFocus.focused(list.map(r => r.control));
        if (list.length > 0)
            list[Math.max(0, at)].edit();
    }

    // Tab coming in lands on the scope itself: the first level takes the
    // focus. Focus going to an item inside (a value field opened for
    // typing, a clicked control) stays there
    onActiveFocusChanged: {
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

pragma ComponentBehavior: Bound

import QtQuick

import qs.ui.controls

// A boxed field for a value as text: shows `current` while it isn't focused; Enter or leaving emits
// `committed` with a changed text, Esc puts `current` back (then `accepted` / `cancelled`).
Field {
    id: root

    property string current: ""

    signal committed(text: string)

    function commit(): void {
        if (text !== current)
            committed(text);
    }

    boxed: true
    keyFilter: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            commit();
        else if (event.key === Qt.Key_Escape)
            setText(current);
        return false;
    }
    Component.onCompleted: setText(current)
    onCurrentChanged: if (!activeFocus)
        setText(current)
    onActiveFocusChanged: if (!activeFocus)
        commit()
}

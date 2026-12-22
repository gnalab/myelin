pragma ComponentBehavior: Bound

import QtQuick

import qs.controls

// A boxed form field. `form` has `busy` (read-only meanwhile), `submit()` (Enter), `cancel()` (Esc) and
// `reveal()` (called when the field takes the keyboard).
Field {
    id: root

    property var form: null

    boxed: true
    readOnly: root.form?.busy ?? false
    onAccepted: root.form?.submit()
    onCancelled: root.form?.cancel()
    onActiveFocusChanged: {
        if (root.activeFocus)
            root.form?.reveal();
    }
}

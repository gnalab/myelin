pragma ComponentBehavior: Bound

import QtQuick

import qs.controls

// A text field of a form (FormRow): boxed. `form` is the form it belongs to,
// an object with `busy` (the field is read-only meanwhile, e.g. while it
// connects), `submit()` (Enter), `cancel()` (Esc) and `reveal()` (the field
// took the keyboard: the form scrolls it into view).
Field {
    id: root

    // Shadows Field's piece: Field doesn't declare it virtual yet, so it
    // can't be an override
    // qmllint disable property-override
    readonly property string piece: "FormField"
    // qmllint enable property-override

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

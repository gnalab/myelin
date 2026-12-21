pragma ComponentBehavior: Bound

import QtQuick

import qs.controls

// One of a few values of a form (FormRow): `options` ({ value, label }), the
// chosen `value`; a pick emits `chosen(value)`, ignored while `form` (as
// FormField's) is busy. A Segmented, where the design draws a dropdown:
// there is no dropdown control.
Segmented {
    id: root

    override readonly property string piece: "Choice"

    property var options: []
    property string value
    property var form: null

    signal chosen(string value)

    model: options.map(o => o.label)
    current: options.findIndex(o => o.value === value)
    onPicked: index => {
        if (!(root.form?.busy ?? false))
            root.chosen(root.options[index].value);
    }
}

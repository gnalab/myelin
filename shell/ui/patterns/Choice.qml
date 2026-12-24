pragma ComponentBehavior: Bound

import QtQuick

import qs.ui.controls

// One of a few values of a form: `options` of { value, label }; a pick emits `chosen(value)`, ignored while
// `form` is busy
Segmented {
    id: root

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

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.ui.widgets

import "../../lib/Ancestor.js" as Ancestor

// A colour as text, for a row's end slot: swatches lineGap apart, then a ValueField. With `presets` a swatch each
// (a click emits `picked(colour)`; the one matching `current` selected) and the field as wide as a hex colour
// (Theme.formLabelWidth); else one swatch of `sample` (the colour `current` names, transparent for none) before
// a field as wide as the row's other fields (ItemRow.endShare). The field shows `current` and emits
// `committed`, `accepted` and `cancelled` as a ValueField does.
RowLayout {
    id: root

    property string current: ""
    property var presets: []
    property color sample: "transparent"
    readonly property ValueField field: valueField
    // The row whose end slot it is in
    readonly property ItemRow endRow: Ancestor.nearest(root, p => (p as ItemRow) !== null) as ItemRow

    signal picked(colour: string)
    signal committed(text: string)
    signal accepted
    signal cancelled

    spacing: Theme.lineGap

    Swatch {
        visible: root.presets.length === 0
        color: root.sample
    }

    Repeater {
        model: root.presets

        Swatch {
            required property string modelData

            objectName: "preset"
            selectable: true
            selected: modelData.toLowerCase() === root.current.toLowerCase()
            color: modelData
            onPicked: root.picked(modelData)
        }
    }

    ValueField {
        id: valueField

        Layout.preferredWidth: root.presets.length > 0 || root.endRow === null ? Theme.formLabelWidth : root.endRow.endShare
        current: root.current
        onCommitted: text => root.committed(text)
        onAccepted: root.accepted()
        onCancelled: root.cancelled()
    }
}

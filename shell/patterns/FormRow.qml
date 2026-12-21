pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// A line of a form: its `label` on the label column (Theme.formLabelWidth),
// then the line's own items (a FormField, a Choice, a read-only value); the
// label starts and the items end at the rows' inset (Theme.rowPadding)
RowLayout {
    id: root

    readonly property string piece: "FormRow"

    property string label
    property color labelColor: Theme.inkDim

    Layout.fillWidth: true
    Layout.leftMargin: Theme.rowPadding
    Layout.rightMargin: Theme.rowPadding
    spacing: Theme.rowPadding

    Label {
        Layout.preferredWidth: Theme.formLabelWidth
        text: root.label
        color: root.labelColor
        font.pixelSize: Theme.smallFontSize
    }
}

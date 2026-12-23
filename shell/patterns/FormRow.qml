pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// A form line: `label` in the label column (Theme.formLabelWidth), then its items (FormField, Choice, a
// value); label start and items end at Theme.rowPadding
RowLayout {
    id: root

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

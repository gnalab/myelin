pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import qs.theme
import qs.widgets

// A form line, a row (one row high, more for taller items): `label` in the label column
// (Theme.formLabelWidth), then its items (FormField, Choice, a value); label start and items end at
// Theme.rowPadding
T.Control {
    id: root

    property string label
    property color labelColor: Theme.inkDim
    default property alias content: line.data

    Layout.fillWidth: true
    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: Math.max(Theme.rowHeight, implicitContentHeight + topPadding + bottomPadding)
    horizontalPadding: Theme.rowPadding

    contentItem: RowLayout {
        id: line

        spacing: Theme.rowPadding

        Label {
            Layout.preferredWidth: Theme.formLabelWidth
            text: root.label
            color: root.labelColor
            font.pixelSize: Theme.smallFontSize
        }
    }
}

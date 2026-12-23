pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import qs.theme

// A line of text buttons: the first button's label on the text inset (its own padding before it), the last
// button ending at the row inset; items `spacing` apart
T.Control {
    id: root

    default property alias content: line.data

    Layout.fillWidth: true
    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: implicitContentHeight + topPadding + bottomPadding
    leftPadding: Theme.rowPadding - Theme.buttonPadding
    rightPadding: Theme.rowPadding
    spacing: Theme.gap

    contentItem: RowLayout {
        id: line

        spacing: root.spacing
    }
}

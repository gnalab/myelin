pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import qs.theme

// A line of text buttons at the row size (Place.js): the first button's label on the text inset (its own
// padding before it), the last button ending at the row inset; items `spacing` apart
T.Control {
    id: root

    default property alias content: line.data
    readonly property string place: "row"

    Layout.fillWidth: true
    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: implicitContentHeight + topPadding + bottomPadding
    leftPadding: Theme.rowPadding - Theme.buttonPadding
    rightPadding: Theme.rowPadding
    spacing: Theme.lineGap

    // The line sits in a column so a line without a filling item keeps its items together at the start (a Control's
    // contentItem takes its full width, which spreads a bare RowLayout's items apart)
    contentItem: ColumnLayout {
        RowLayout {
            id: line

            Layout.fillWidth: true
            spacing: root.spacing
        }
    }
}

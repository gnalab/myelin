pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import qs.theme

// A form's action line, a row (one row high, more for a wrapped note): its items (a note that fills the
// start, then the buttons, at the form size: Place.js) centred in it, inset by Theme.rowPadding like the
// form's lines
T.Control {
    id: root

    default property alias content: line.data
    readonly property string place: "form"

    Layout.fillWidth: true
    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: Math.max(Theme.rowHeight, implicitContentHeight + topPadding + bottomPadding)
    horizontalPadding: Theme.rowPadding

    // The line sits in a column so a line without a filling item keeps its buttons together at the end (a Control's
    // contentItem takes its full width, which spreads a bare RowLayout's items apart)
    contentItem: ColumnLayout {
        RowLayout {
            id: line

            Layout.fillWidth: true
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: Theme.lineGap
        }
    }
}

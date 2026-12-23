pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import qs.theme

// A form's action line, a row (one row high, more for a wrapped note): its items (a note that fills the
// start, then the buttons) centred in it, inset by Theme.rowPadding like the form's lines
T.Control {
    id: root

    default property alias content: line.data

    Layout.fillWidth: true
    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: Math.max(Theme.rowHeight, implicitContentHeight + topPadding + bottomPadding)
    horizontalPadding: Theme.rowPadding

    contentItem: RowLayout {
        id: line

        spacing: Theme.gap
    }
}

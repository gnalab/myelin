pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme

// Rows in a box: `kind` "group" (a notification app's entries, faint fill) or "open" (a row grown to
// show its details, lit like a selection). Padding above and below only, so the fill reaches the panel's
// edge and rows sit where rows do. An optional `header` line; `opened` false shows the header alone.
// `temporary`: a box that opens on a press in a panel (a form, a search); while one shows, its PanelView
// keeps the lists' rooms, and it measures the panel at rest with `restRoom` in its place (the row it
// stands for; negative takes a gap away).
Rectangle {
    id: root

    property string kind: "group"
    property bool opened: true
    property bool temporary: false
    property real restRoom: 0
    property alias header: headerRow.data
    default property alias content: body.data

    Layout.fillWidth: true
    implicitHeight: column.implicitHeight + 2 * Theme.groupPadding
    radius: Theme.boxRadius
    color: kind === "open" ? Theme.selection : Theme.fillSubtle

    ColumnLayout {
        id: column

        y: Theme.groupPadding
        width: root.width
        spacing: 0

        RowLayout {
            id: headerRow

            Layout.fillWidth: true
            Layout.preferredHeight: Theme.groupHeaderHeight - 2 * Theme.groupPadding
            Layout.leftMargin: Theme.rowPadding
            Layout.rightMargin: Theme.groupPadding
            // The box's padding again between the header and the rows
            Layout.bottomMargin: body.visible ? Theme.groupPadding : 0
            visible: children.length > 0
            spacing: Theme.gap
        }

        ColumnLayout {
            id: body

            Layout.fillWidth: true
            visible: root.opened && children.length > 0
            spacing: Theme.rowGap
        }
    }
}

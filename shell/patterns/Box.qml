pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme

// Rows in a box. `kind` "group": a group of rows (a notification app's
// entries) on the faint fill; "open": one row grown to show its details, lit
// like a selection, its form lines under it. Corners Theme.boxRadius; the
// box's padding (Theme.groupPadding) above and below its content and none at
// the sides, so its fill reaches the panel's edge and the rows inside sit
// where rows do. `header`: an optional header line of Theme.groupHeaderHeight
// (its controlHeight buttons with the box's padding above and below them),
// from the row padding at the start to the box's padding at the end.
// `opened`: the content shows under the header (false: the header alone).
Rectangle {
    id: root

    readonly property string piece: "Box"

    property string kind: "group"
    property bool opened: true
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

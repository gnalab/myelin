pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme

// Rows in a box: `kind` "group" (faint fill) or "open" (a row grown to show its details, lit like a
// selection). Padding above and below only, so the fill reaches the panel's edge. Optional `header`;
// `opened` false shows it alone. `temporary`: a box opened by a press (a form, a search); while it shows its
// PanelView keeps the lists' rooms and measures the panel at rest with `restRoom` in its place: the item it
// `standsFor` (the row it opened from), or nothing, the gap above it too.
Rectangle {
    id: root

    property string kind: "group"
    property bool opened: true
    property bool temporary: false
    property Item standsFor: null
    readonly property real restRoom: standsFor !== null ? standsFor.implicitHeight : -((parent as ColumnLayout)?.spacing ?? 0)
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

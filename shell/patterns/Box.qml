pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme

// A head row and the rows under it in a box: `kind` "group" (faint fill) or "open" (a row grown to show its
// details, lit like a selection). The fill starts at the `head` row's top edge; the body's rows follow
// rowGap apart, Theme.rowInset under the last; nothing at the sides, so the fill reaches the panel's edge.
// The box marks its head (ItemRow.boxHead): no fill of its own. `opened` false shows the head alone as a plain
// row (no fill, its own hover and selection): a row that opens into a box is one Box.
// `temporary`: a box opened by a press (a form, a search); while it shows opened its PanelView keeps the
// lists' rooms and measures the panel at rest with `restRoom` in its place: the item it `standsFor` (the row
// it opened from), or nothing, the gap above it too.
Rectangle {
    id: root

    property string kind: "group"
    property bool opened: true
    property bool temporary: false
    property Item standsFor: null
    readonly property real restRoom: standsFor !== null ? standsFor.implicitHeight : -((parent as ColumnLayout)?.spacing ?? 0)
    property ItemRow head: null
    default property alias content: body.data

    Layout.fillWidth: true
    // By the body's own visibility, not its parents': the height stays while the box isn't shown
    implicitHeight: column.implicitHeight + (body.shown ? Theme.rowInset : 0)
    radius: Theme.boxRadius
    color: !opened ? "transparent" : kind === "open" ? Theme.selection : Theme.fillSubtle

    // The head in its place, as wide as the box
    Binding {
        target: root.head
        property: "parent"
        value: headSlot
    }

    Binding {
        target: root.head
        property: "width"
        value: headSlot.width
    }

    Binding {
        target: root.head
        property: "boxHead"
        value: root.opened
    }

    ColumnLayout {
        id: column

        width: root.width
        spacing: Theme.rowGap

        Item {
            id: headSlot

            Layout.fillWidth: true
            implicitHeight: root.head?.implicitHeight ?? 0
            visible: root.head !== null
        }

        ColumnLayout {
            id: body

            readonly property bool shown: root.opened && children.length > 0

            Layout.fillWidth: true
            visible: shown
            spacing: Theme.rowGap
        }
    }
}

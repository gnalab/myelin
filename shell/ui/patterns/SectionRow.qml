pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

// The root of a row in a ListBox in sections (ListBox.sectionOf): the row that starts a section shows the
// section's title over its content, and a Divider above it when a section is above.
Item {
    id: root

    required property int index
    default property alias content: section.content
    readonly property ListBox list: ListView.view as ListBox
    readonly property bool starts: list !== null && list.startsSection(index)

    width: ListView.view ? ListView.view.width : implicitWidth
    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column

        width: root.width
        spacing: 0

        Divider {
            visible: root.starts && root.index > 0
        }

        Section {
            id: section

            title: root.starts ? root.list.sectionAt(root.index) : ""
        }
    }
}

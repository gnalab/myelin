pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.ui.widgets

// A panel's last line: one hairline on its top pixel row, then groupGap, then text buttons or other items
// (`actions`, at most as wide as they need) at the start, controls (`trailing`) or a `count` at the end
ButtonLine {
    id: root

    property string count: ""
    property alias actions: actionsRow.data
    property alias trailing: trailingRow.data

    spacing: Theme.rowPadding
    topPadding: Theme.groupGap

    background: Item {
        Hairline {
            width: parent.width
        }
    }

    RowLayout {
        id: actionsRow

        // Shrinks below its items' width only when the line has no room (a long name elides)
        Layout.fillWidth: true
        Layout.maximumWidth: implicitWidth
        spacing: Theme.lineGap
    }

    Item {
        Layout.fillWidth: true
    }

    Label {
        visible: text !== ""
        text: root.count
        textFormat: Text.PlainText
        role: "secondary"
        tabular: true
    }

    RowLayout {
        id: trailingRow

        Layout.fillWidth: false
        visible: children.length > 0
        spacing: Theme.lineGap
    }
}

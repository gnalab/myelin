pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// A panel's last line: text buttons (`actions`) at the start, at most one named switch (`trailing`) or a
// `count` at the end.
RowLayout {
    id: root

    property string count: ""
    property alias actions: actionsRow.data
    property alias trailing: trailingRow.data

    Layout.fillWidth: true
    Layout.leftMargin: Theme.rowPadding - Theme.buttonPadding
    Layout.rightMargin: Theme.rowPadding
    spacing: Theme.rowPadding

    RowLayout {
        id: actionsRow

        Layout.fillWidth: false
        spacing: Theme.gap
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
        spacing: Theme.gap
    }
}

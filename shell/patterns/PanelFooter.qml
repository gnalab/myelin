pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// A panel's last line, the header's mirror: text buttons at the start
// (`actions`, the first one's label on the text inset), then at the end at
// most one named switch (`trailing`, a Label before the Switch) or a
// `count` ("4 notifications"). An action that opens something in place is a
// row at the list's end, not a footer button.
RowLayout {
    id: root

    readonly property string piece: "PanelFooter"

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

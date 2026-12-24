pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.ui.widgets

// A line of a PanelHeader: optional `glyph`, bold `title` with its `status` under it, or `tabs` in their place;
// `trailing` at the end. A row high (with a status two lines: Theme.rowHeightTall), its content centred in it
// on the row inset; with tabs a line of controls, as high as they are.
Item {
    id: root

    property string title: ""
    property string status: ""
    property string statusTone: ""
    property string glyph: ""
    property alias glyphColor: glyphIcon.color
    property alias tabs: tabsSlot.data
    property alias trailing: trailingRow.data
    readonly property bool hasTabs: tabsSlot.children.length > 0

    Layout.fillWidth: true
    implicitWidth: line.implicitWidth + 2 * Theme.rowPadding
    implicitHeight: hasTabs ? line.implicitHeight : Math.max(status !== "" ? Theme.rowHeightTall : Theme.rowHeight, line.implicitHeight)

    RowLayout {
        id: line

        x: Theme.rowPadding
        width: root.width - 2 * Theme.rowPadding
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.rowPadding

        Item {
            Layout.preferredWidth: Theme.rowIconSize
            Layout.preferredHeight: Theme.rowIconSize
            visible: root.glyph !== ""

            Icon {
                id: glyphIcon

                anchors.centerIn: parent
                width: Theme.iconMedium
                height: Theme.iconMedium
                name: root.glyph
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: !root.hasTabs
            spacing: Theme.rowGap

            Label {
                Layout.fillWidth: true
                text: root.title
                textFormat: Text.PlainText
                role: "title"
            }

            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.status
                textFormat: Text.PlainText
                role: "secondary"
                tone: root.statusTone
            }
        }

        RowLayout {
            id: tabsSlot

            Layout.fillWidth: true
            visible: root.hasTabs
            spacing: 0
        }

        RowLayout {
            id: trailingRow

            // The line's end slot: controls at the row size
            readonly property string place: "row"

            // Only as wide as its items (a nested layout fills by default)
            Layout.fillWidth: false
            visible: children.length > 0
            spacing: Theme.lineGap
        }
    }
}

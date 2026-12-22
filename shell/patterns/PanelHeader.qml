pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// A panel's first line, what you're looking at: an optional `glyph` (a
// Lucide name; `glyphColor` its colour) on the lead column, then the `title`
// (bold) and its `status` line under it (`statusTone`: a Label tone for it,
// as Section's), or `tabs` across the line in their place (a Segmented, its
// content centred); at the end `trailing`, one switch or state word (a
// switch named by a Label before it). On the rows' grid: the row padding at
// both ends, the glyph in the lead box, the title on the text column after
// it. At least a row high. A panel starts with this or with its main
// control, never both.
Item {
    id: root

    readonly property string piece: "PanelHeader"

    property string title: ""
    property string status: ""
    property string statusTone: ""
    property string glyph: ""
    property alias glyphColor: glyphIcon.color
    property alias tabs: tabsSlot.data
    property alias trailing: trailingRow.data

    Layout.fillWidth: true
    implicitWidth: line.implicitWidth + 2 * Theme.rowPadding
    implicitHeight: Math.max(Theme.rowHeight, line.implicitHeight)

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
            visible: tabsSlot.children.length === 0
            spacing: Theme.gapTight

            Label {
                Layout.fillWidth: true
                text: root.title
                textFormat: Text.PlainText
                role: "title"
                font.weight: Font.Bold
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

        // The tabs take the line's free width (a Segmented with
        // Layout.fillWidth)
        RowLayout {
            id: tabsSlot

            Layout.fillWidth: true
            visible: children.length > 0
            spacing: 0
        }

        RowLayout {
            id: trailingRow

            // Only as wide as its items (a nested layout fills by default)
            Layout.fillWidth: false
            visible: children.length > 0
            spacing: Theme.gap
        }
    }
}

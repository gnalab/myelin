pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.theme
import qs.widgets

// A section: a header line (`title` per theme.labels, `status` under it in `statusTone`, `trailing` at
// its end) and the content under it; no gap above, a Divider parts groups. `folds`: the header is a click
// that opens and closes the content (`folded`, `toggled`). Without content it is the header alone.
// `first` is read by nothing.
ColumnLayout {
    id: root

    property string title: ""
    property string status: ""
    property string statusTone: ""
    property bool folds: false
    property bool folded: false
    property bool first: false
    property alias trailing: trailingRow.data
    default property alias content: body.data
    readonly property Item header: headerLine

    signal toggled

    Layout.fillWidth: true
    spacing: 0

    Item {
        id: headerLine

        Layout.fillWidth: true
        Layout.bottomMargin: Theme.sectionGapBelow
        implicitHeight: Math.max(Theme.headerHeight, line.implicitHeight)

        HoverFill {
            radius: Theme.rowRadius
            color: Theme.hover
            shown: root.folds && hover.hovered
        }

        HoverHandler {
            id: hover

            enabled: root.folds
        }

        TapHandler {
            enabled: root.folds
            onTapped: {
                root.folded = !root.folded;
                root.toggled();
            }
        }

        RowLayout {
            id: line

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Theme.rowPadding
            anchors.rightMargin: Theme.rowPadding
            spacing: Theme.rowPadding

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Label {
                    Layout.fillWidth: true
                    text: Theme.capsLabels ? root.title.toUpperCase() : root.title
                    textFormat: Text.PlainText
                    color: Theme.capsLabels ? Theme.inkMuted : Theme.inkDim
                    font.pixelSize: Theme.capsLabels ? Theme.tinyFontSize : Theme.fontSize
                    font.weight: Theme.capsLabels ? Font.DemiBold : Font.Bold
                    font.letterSpacing: Theme.capsLabels ? 0.12 * Theme.tinyFontSize : 0
                }

                Label {
                    Layout.fillWidth: true
                    visible: root.status !== ""
                    text: root.status
                    textFormat: Text.PlainText
                    role: "secondary"
                    tone: root.statusTone
                }
            }

            RowLayout {
                id: trailingRow

                // Only as wide as its items (a nested layout fills by default)
                Layout.fillWidth: false
                spacing: Theme.gap
            }

            Icon {
                visible: root.folds
                implicitWidth: Theme.iconSmall
                implicitHeight: Theme.iconSmall
                name: root.folded ? "chevron-right" : "chevron-down"
                color: Theme.inkDim
            }
        }
    }

    ColumnLayout {
        id: body

        Layout.fillWidth: true
        visible: children.length > 0 && !(root.folds && root.folded)
        spacing: Theme.rowGap
    }
}

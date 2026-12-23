pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// A section: a header line (`title` per theme.labels, `status` in `statusTone`, `trailing`; none without a
// title) and the content under it, its rows rowGap apart; no gap above. `divided`: a Divider above, the one
// separator between groups. `folds`: a header click opens and closes the content (`folded`, `toggled`).
ColumnLayout {
    id: root

    property string title: ""
    property string status: ""
    property string statusTone: ""
    property bool folds: false
    property bool folded: false
    property bool divided: false
    property alias trailing: trailingRow.data
    default property alias content: body.data
    readonly property Item header: headerLine

    signal toggled

    Layout.fillWidth: true
    spacing: 0

    Divider {
        visible: root.divided
    }

    FoldHeader {
        id: headerLine

        Layout.fillWidth: true
        visible: root.title !== ""
        Layout.bottomMargin: Theme.sectionGapBelow
        implicitHeight: Math.max(Theme.headerHeight, line.implicitHeight)
        folds: root.folds
        open: !root.folded
        onToggled: {
            root.folded = !root.folded;
            root.toggled();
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
                name: headerLine.chevron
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

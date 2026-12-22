pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.theme
import qs.widgets

// A section: its header and the content under it. The header is a line
// Theme.headerHeight tall (taller only by a status line), with
// Theme.sectionGapBelow under it and no gap above: what parts it from the
// group before is the Divider there. In it, at the inset: `title`
// (theme.labels: sentence case, bold, inkDim; or with "caps" upper case,
// small, letter-spaced, inkMuted) and `status` under it (the section's
// state, in the secondary role; `statusTone` a Label tone for it: "bad" for
// a failure, "muted" for stale numbers); `trailing` items at its end (a switch, a
// count, a word). `folds`: the header opens and closes the content (a
// chevron at its end; the whole header is a click and lights under the
// pointer); `folded` says it is closed, `toggled` that a click changed it.
// Without content it is the header alone, for a list whose rows follow it
// (a ListView, a Repeater). `header`: the header line.
//
// `first` is kept only for the views that still set it (no Section has a
// gap above any more); it goes once they part their groups with Dividers.
ColumnLayout {
    id: root

    virtual readonly property string piece: "Section"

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
                path: root.folded ? Icons.chevronRight : Icons.chevronDown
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

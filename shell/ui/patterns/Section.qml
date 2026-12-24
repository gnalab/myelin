pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import qs.ui.controls

import qs.theme
import qs.ui.widgets

// A section: a header line (`title` per theme.labels, `status` in `statusTone`, `trailing`; none without a
// title) and the content under it: rows rowGap apart, a part that isn't a row (a button, a Note, a ButtonLine,
// a Segmented, a titled Section) groupGap from what is next to it; no gap above. An untitled Section is rows.
// The content column's spacing gives rowGap between the items shown by their own `visible`, also while the
// panel is hidden (a layout skips only an item hidden itself), so a hidden panel measures its rows' gaps; a
// part adds the rest of groupGap above it.
// `folds`: a header click opens and closes the content (`folded`, `toggled`).
ColumnLayout {
    id: root

    property string title: ""
    property string status: ""
    property string statusTone: ""
    property bool folds: false
    property bool folded: false
    property alias trailing: trailingRow.data
    default property alias content: body.data
    readonly property Item header: headerLine

    signal toggled

    function isPart(item: Item): bool {
        const section = item as Section;
        return (item as T.AbstractButton) !== null || (item as Note) !== null || (item as ButtonLine) !== null || (item as Segmented) !== null || section !== null && section.title !== "";
    }

    // What content item `at` adds to the column's rowGap above it: the rest of groupGap next to a part, none
    // above the first shown
    function gapAt(at: int): real {
        const items = body.children;
        for (let i = at - 1; i >= 0; i--) {
            const above = items[i];
            if (above.visible && (above as Repeater) === null)
                return isPart(above) || isPart(items[at]) ? Theme.groupGap - Theme.rowGap : 0;
        }
        return 0;
    }

    function placeParts(): void {
        const items = body.children;
        for (let i = 0; i < items.length; i++) {
            const at = i;
            items[at].Layout.topMargin = Qt.binding(() => root.gapAt(at));
        }
    }

    Layout.fillWidth: true
    spacing: 0

    FoldHeader {
        id: headerLine

        Layout.fillWidth: true
        visible: root.title !== ""
        Layout.bottomMargin: Theme.rowGap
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
                    role: "heading"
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

                // The title line's end slot: controls at the row size
                readonly property string place: "row"

                // Only as wide as its items (a nested layout fills by default)
                Layout.fillWidth: false
                spacing: Theme.lineGap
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

        onChildrenChanged: root.placeParts()
    }
}

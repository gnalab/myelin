pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// What a list shows while empty: `text` and an optional muted `reason`, centred in at least the height of
// two of that list's rows; `extra` (from its PanelView) is room it takes on top.
Item {
    id: root

    property string text: ""
    property string reason: ""
    property real extra: 0
    // Two rows and their gap of the list right after it among its siblings (a ListBox, or a ScrollBox of one
    // row height); else two one-line rows
    readonly property real twoRows: {
        const c = parent?.children ?? [];
        let next = null;
        for (let i = 0; i + 1 < c.length; i++) {
            if (c[i] === root)
                next = c[i + 1];
        }
        const box = next as ListBox;
        const scroll = next as ScrollBox;
        const row = box?.rowHeight ?? scroll?.rowHeight ?? 0;
        return row > 0 ? 2 * row + (box?.spacing ?? scroll.spacing) : Theme.emptyHeight;
    }

    Layout.fillWidth: true
    Layout.fillHeight: true
    implicitWidth: lines.implicitWidth
    implicitHeight: Math.max(twoRows, lines.implicitHeight) + extra

    ColumnLayout {
        id: lines

        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        spacing: Theme.gapTight

        Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.text
            textFormat: Text.PlainText
        }

        Label {
            Layout.fillWidth: true
            visible: root.reason !== ""
            horizontalAlignment: Text.AlignHCenter
            text: root.reason
            textFormat: Text.PlainText
            role: "secondary"
            color: Theme.inkMuted
        }
    }
}

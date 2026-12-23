pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// What a list shows while empty: `text` and an optional muted `reason`, centred in at least the room of what
// it `standsFor`: two rows of a list (ListBox, ScrollBox) and the gap between, another item's height, nothing
// set two one-line rows; `extra` (from its PanelView) is room it takes on top.
Item {
    id: root

    property string text: ""
    property string reason: ""
    property real extra: 0
    property Item standsFor: null
    readonly property real room: {
        const box = standsFor as ListBox;
        const scroll = standsFor as ScrollBox;
        if (box !== null || scroll !== null)
            return 2 * (box?.rowHeight ?? scroll.rowHeight) + Theme.rowGap;
        return standsFor !== null ? standsFor.implicitHeight : Theme.emptyHeight;
    }

    Layout.fillWidth: true
    Layout.fillHeight: true
    implicitWidth: lines.implicitWidth
    implicitHeight: Math.max(room, lines.implicitHeight) + extra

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

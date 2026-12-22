pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// What a list shows while empty: `text` and an optional muted `reason`, centred in at least
// Theme.emptyHeight; `extra` (from its PanelView) is room it takes on top.
Item {
    id: root

    property string text: ""
    property string reason: ""
    property real extra: 0

    Layout.fillWidth: true
    Layout.fillHeight: true
    implicitWidth: lines.implicitWidth
    implicitHeight: Math.max(Theme.emptyHeight, lines.implicitHeight) + extra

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

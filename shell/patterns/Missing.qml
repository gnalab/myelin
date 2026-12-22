pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

// A missing tool as an EmptyState. `tool`: Tools.missing()'s { cmd, text, reason }, or null to hide.
Item {
    id: root

    property var tool: null

    Layout.fillWidth: true
    visible: tool !== null
    implicitWidth: empty.implicitWidth
    implicitHeight: empty.implicitHeight

    EmptyState {
        id: empty

        anchors.fill: parent
        text: root.tool?.text ?? ""
        reason: root.tool?.reason ?? ""
    }
}

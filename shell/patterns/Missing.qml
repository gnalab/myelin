pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

// A feature's tool that isn't there, as an EmptyState: "<tool> not found",
// then what it costs under it. `tool` is what Tools.missing(cmd, what)
// gives: { cmd, text, reason } while the command is missing, else null
// (then this hides).
Item {
    id: root

    readonly property string piece: "Missing"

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

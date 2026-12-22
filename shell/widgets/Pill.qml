pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// A label in a pill, never a button: "+3", LIVE. `kind`: "plain", "accent" or "live" (the bad fill,
// white bold capitals). `lit`: brighter (the tray's +n under the pointer).
Rectangle {
    id: root

    property string text
    property string kind: "plain"
    property bool lit: false

    implicitWidth: Math.ceil(label.implicitWidth) + 2 * Theme.pillPadding
    implicitHeight: Theme.pillHeight
    radius: height / 2
    color: kind === "live" ? Theme.badFill : kind === "accent" ? Theme.accentSoft : lit ? Theme.fill : Theme.fillSubtle

    Label {
        id: label

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        text: root.kind === "live" ? root.text.toUpperCase() : root.text
        textFormat: Text.PlainText
        fit: "value"
        role: "caption"
        color: root.kind === "live" ? Theme.inkOnBad : root.kind === "accent" ? Theme.accentInk : root.lit ? Theme.ink : Theme.inkDim
        tabular: true
        font.weight: root.kind === "live" ? Font.Bold : Font.Normal
        font.letterSpacing: root.kind === "live" ? 0.08 * Theme.tinyFontSize : 0
    }
}

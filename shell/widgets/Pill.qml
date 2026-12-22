pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// A label in a pill, never a button: "+3", LIVE. `kind`: "plain", "accent" or "live" (the bad fill,
// white bold capitals). `lit`: brighter (the tray's +n under the pointer).
Rectangle {
    id: root

    property string text
    property string kind: "plain"
    property string icon: ""
    property bool lit: false

    // With an icon: a small gap, the icon, the text and the padding
    implicitWidth: Math.ceil(label.implicitWidth) + Theme.pillPadding + (icon !== "" ? Theme.gapSmall + glyph.width + Theme.gapTight : Theme.pillPadding)
    implicitHeight: Theme.pillHeight
    radius: height / 2
    color: kind === "live" ? Theme.badFill : kind === "accent" ? Theme.accentSoft : lit ? Theme.fill : Theme.fillSubtle

    Icon {
        id: glyph

        anchors.left: parent.left
        anchors.leftMargin: Theme.gapSmall
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.iconSmall
        height: Theme.iconSmall
        visible: root.icon !== ""
        name: root.icon
        color: label.color
    }

    Label {
        id: label

        anchors.horizontalCenter: root.icon !== "" ? undefined : parent.horizontalCenter
        anchors.left: root.icon !== "" ? glyph.right : undefined
        anchors.leftMargin: root.icon !== "" ? Theme.gapTight : 0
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

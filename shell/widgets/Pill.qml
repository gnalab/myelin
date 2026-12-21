import QtQuick

import qs.theme

// A label in a pill, Theme.pillHeight tall: a count, a tag or a state, e.g.
// "+3" (the bar's folded tray icons, the peeks waiting behind a notification
// peek) or LIVE (a stream). A label only, never a button. `kind`: "plain"
// (the default: fillSubtle, inkDim), "accent" (accentSoft, accentInk) or
// "live" (the bad fill, white bold capitals).
//
// `lit` (brighter: the pointer is on it) and `icon` (an Icons path before the
// text: a back chevron) are for the uses that still make it clickable (the
// search field's back chip, the tray's +n); they go once those are an
// IconButton and a FoldRow.
Rectangle {
    id: root

    readonly property string piece: "Pill"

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
        path: root.icon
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
        // White on the bad fill in both looks (the design's LIVE): Theme has
        // no ink for the bad fill, and inkOnAccent is the background in the
        // palette look
        color: root.kind === "live" ? Theme.inkOnBad : root.kind === "accent" ? Theme.accentInk : root.lit ? Theme.ink : Theme.inkDim
        tabular: true
        font.weight: root.kind === "live" ? Font.Bold : Font.Normal
        font.letterSpacing: root.kind === "live" ? 0.08 * Theme.tinyFontSize : 0
    }
}

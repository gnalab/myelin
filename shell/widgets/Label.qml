import QtQuick

import qs.theme

// The island's text. `role` picks its size and colour from the type scale:
// "title" (titleFontSize, ink), "body" (fontSize, ink; the default),
// "secondary" (smallFontSize, inkDim), "caption" (tinyFontSize, inkMuted)
// and "code" (fonts.mono at the body size, ink). `tone` adds a meaning on
// any role, in its colour: "accent" (accentInk), "warn", "good" or "bad".
// `mono`: code, a command or keys, in fonts.mono at the role's size.
// `tabular`: a number that changes (a clock, a percentage, a count, a time),
// with every digit as wide as the others (OpenType tnum), so the text
// doesn't jitter or shift as it counts.
Text {
    readonly property string piece: "Label"

    property string role: "body"
    property string tone: ""
    property bool mono: false
    property bool tabular: false

    color: tone === "accent" ? Theme.accentInk : tone === "warn" ? Theme.warn : tone === "good" ? Theme.good : tone === "bad" ? Theme.bad : role === "secondary" ? Theme.inkDim : role === "caption" ? Theme.inkMuted : Theme.ink
    elide: Text.ElideRight
    font.family: mono || role === "code" ? Theme.monoFont : Theme.font
    font.pixelSize: role === "title" ? Theme.titleFontSize : role === "secondary" ? Theme.smallFontSize : role === "caption" ? Theme.tinyFontSize : Theme.fontSize
    font.features: tabular ? Theme.tabularDigits : ({})
}

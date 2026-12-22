pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme

// The island's text. `role` picks its size and colour from the type scale:
// "title" (titleFontSize, ink), "body" (fontSize, ink; the default),
// "secondary" (smallFontSize, inkDim), "caption" (tinyFontSize, inkMuted)
// and "code" (fonts.mono at the body size, ink). `tone` adds a meaning on
// any role, in its colour: "accent" (accentInk), "warn", "good", "bad" or
// "muted" (inkMuted: numbers kept from before, stale).
// `fit` says what kind of text it is, and so how it gives way when it is
// short of room:
//   "name"    (the default) an app, a network, a device: elides at its end
//   "title"   a playing track's title: elides at its end (ScrollingLabel
//             scrolls it on its own)
//   "label"   a fixed word beside a value: elides at its end; the row drops
//             it before the value
//   "path"    a file, a folder, a URL: elides in the middle, so its end
//             (the file's name) stays
//   "value"   a percent, a time, a count, a state: never elides; a layout
//             never gives it less than its whole width
//   "action"  a button's words: never elide either
// (ScrollingLabel reads it too: which of them scroll, and when.)
// `mono`: code, a command or keys, in fonts.mono at the role's size.
// `tabular`: a number that changes (a clock, a percentage, a count, a time),
// with every digit as wide as the others (OpenType tnum), so the text
// doesn't jitter or shift as it counts.
Text {
    readonly property string piece: "Label"

    property string role: "body"
    property string tone: ""
    property string fit: "name"
    property bool mono: false
    property bool tabular: false
    // A value or an action: the whole text, always
    readonly property bool whole: fit === "value" || fit === "action"

    // Whole pixels: a layout rounds a fractional width down, and the text
    // would be cut by a pixel
    Layout.minimumWidth: whole ? Math.ceil(implicitWidth) : 0
    color: tone === "accent" ? Theme.accentInk : tone === "warn" ? Theme.warn : tone === "good" ? Theme.good : tone === "bad" ? Theme.bad : tone === "muted" ? Theme.inkMuted : role === "secondary" ? Theme.inkDim : role === "caption" ? Theme.inkMuted : Theme.ink
    elide: whole ? Text.ElideNone : fit === "path" ? Text.ElideMiddle : Text.ElideRight
    font.family: mono || role === "code" ? Theme.monoFont : Theme.font
    font.pixelSize: role === "title" ? Theme.titleFontSize : role === "secondary" ? Theme.smallFontSize : role === "caption" ? Theme.tinyFontSize : Theme.fontSize
    font.features: tabular ? Theme.tabularDigits : ({})
}

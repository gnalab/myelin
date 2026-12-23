pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme

// The island's text. `role`: "title", "body" (default), "secondary", "caption", "code". `tone` recolours
// any role: "accent", "warn", "good", "bad", "muted". `fit`, short of room: "name" (default), "title",
// "label" (a row drops it before the value) elide at the end; "path" in the middle; "value" and "action"
// never elide and a layout never gives them less than their width. `tabular`: tnum digits (no jitter).
Text {

    property string role: "body"
    property string tone: ""
    property string fit: "name"
    property bool mono: false
    property bool tabular: false
    readonly property bool whole: fit === "value" || fit === "action"

    // Whole pixels: a layout rounds a fractional width down and would cut the text by a pixel
    Layout.minimumWidth: whole ? Math.ceil(implicitWidth) : 0
    color: tone === "accent" ? Theme.accentInk : tone === "warn" ? Theme.warn : tone === "good" ? Theme.good : tone === "bad" ? Theme.bad : tone === "muted" ? Theme.inkMuted : role === "secondary" ? Theme.inkDim : role === "caption" ? Theme.inkMuted : Theme.ink
    elide: whole ? Text.ElideNone : fit === "path" ? Text.ElideMiddle : Text.ElideRight
    font.family: mono || role === "code" ? Theme.monoFont : Theme.font
    font.pixelSize: role === "title" ? Theme.titleFontSize : role === "secondary" ? Theme.smallFontSize : role === "caption" ? Theme.tinyFontSize : Theme.fontSize
    font.features: tabular ? Theme.tabularDigits : ({})
}

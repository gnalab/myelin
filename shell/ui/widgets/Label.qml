pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme

import "../../lib/LockUnit.js" as LockUnit

// The island's text. `role` gives its size, weight, ink, font and line box (Theme.textRoles): "title", "body"
// (default), "strong", "code", "secondary", "secondaryCode", "control", "caption", "heading". `tone` recolours
// any role: "accent", "warn", "good", "bad", "muted". `fit`, short of room: "name" (default), "title",
// "label" (a row drops it before the value) elide at the end; "path" in the middle; "value" and "action"
// never elide and a layout never gives them less than their width. `tabular`: tnum digits (no jitter).
// Each line is the role's lineBox tall, a wrapping text's wrapBox; the glyphs sit at the top of the box.
// The lock's roles (Theme.lockRoles: "lockClock", "lockName", ...) are sized in the unit of the lock surface
// above (LockUnit.js); one without a line of its own keeps the font's line.
Text {
    id: label

    property string role: "body"
    property string tone: ""
    property string fit: "name"
    property bool tabular: false
    readonly property bool lockRole: role in Theme.lockRoles
    readonly property var roleLook: lockRole ? Theme.lockRole(role, LockUnit.of(label)) : Theme.textRoles[role] ?? Theme.textRoles.body
    readonly property bool whole: fit === "value" || fit === "action"
    // A text that may wrap steps wrapBox, its first line too
    readonly property int lineStep: wrapMode !== Text.NoWrap ? roleLook.wrapBox : roleLook.lineBox

    // Whole pixels: a layout rounds a fractional width down and would cut the text by a pixel
    Layout.minimumWidth: whole ? Math.ceil(implicitWidth) : 0
    color: tone === "accent" ? Theme.accentInk : tone === "warn" ? Theme.warn : tone === "good" ? Theme.good : tone === "bad" ? Theme.bad : tone === "muted" ? Theme.inkMuted : roleLook.ink
    elide: whole ? Text.ElideNone : fit === "path" ? Text.ElideMiddle : Text.ElideRight
    font.family: roleLook.family
    font.pixelSize: roleLook.size
    font.weight: roleLook.weight
    font.letterSpacing: roleLook.spacing
    font.features: tabular ? Theme.tabularDigits : ({})
    lineHeightMode: lineStep > 0 ? Text.FixedHeight : Text.ProportionalHeight
    lineHeight: lineStep > 0 ? lineStep : 1
}

pragma ComponentBehavior: Bound

import QtQuick

// A kind of peek (the compact view of one event; PeekKinds lists them). A
// level or status peek is drawn from what `present` makes of its event's
// data; a wide peek loads `content`.
QtObject {
    // Its name (Peeks.level(kind, ...), Peeks.status(kind, ...))
    required property string kind
    // "level" (a level bar), "status" (a glyph and a line) or "wide"
    property string shape
    // Which peek wins when two wait: "level", "prompt" (a request that
    // waits for an answer), "critical", "status", "normal" or "low" (Peeks
    // holds their order)
    property string rank
    // The panel a click on it opens, or "" for none
    property string opens
    // The section of `opens` (a shared panel's PanelSection, by its
    // objectName, e.g. "look.display") that takes the keyboard when a click
    // opens that panel; "": the panel's lead. Not for a target other than
    // `opens` (a notification's rules may name one).
    property string section
    // Which peek.fullscreen class it follows over a fullscreen window:
    // "level", "critical", "normal", "low", "status" or "always"; empty
    // for a kind whose source decides (the notifications module's)
    property string fullscreen
    // A level or status peek's look from its event's data: data => ({ icon,
    // value, muted, text, textFit, valueFit }). `icon` names an icon of
    // theme/Icons.qml; a level peek reads `value` (the level, 0 to 1) and
    // `muted` (a grey fill, "Muted"), a status peek `text` (in place of the
    // level bar) and `value` (the text after it); `textFit` and `valueFit`
    // (Label fits, "name" when left out) say which of the two is a fixed
    // label, which drops first when they don't fit side by side.
    property var present
    // A wide peek's content (extends PeekContent); empty for the others
    property url content
}

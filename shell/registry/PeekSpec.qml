pragma ComponentBehavior: Bound

import QtQuick

// A peek kind. A level or status peek is drawn from what `present` makes of its event's data; a wide
// peek loads `content`.
QtObject {
    required property string kind
    // "level", "status" or "wide"
    property string shape
    // Which peek wins when two wait: "level", "prompt", "critical", "status", "normal" or "low"
    // (ordered in Peeks)
    property string rank
    // The panel a click opens, or ""
    property string opens
    // The PanelSection objectName ("look.display") that takes the keyboard when the click opens `opens`;
    // "": the panel's lead. Only for `opens`, not another target a notification's rules name.
    property string section
    // Its peek.fullscreen class: "level", "critical", "normal", "low", "status" or "always"; "": its
    // source decides
    property string fullscreen
    // data => ({ icon, value, muted, text, textFit, valueFit }): a level peek reads `value` (0 to 1) and
    // `muted`; a status peek `text` in the bar's place and `value` after it, the fits as LevelRow's
    property var present
    // A wide peek's content (extends PeekContent)
    property url content
}

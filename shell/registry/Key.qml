pragma ComponentBehavior: Bound

import QtQuick

// One settings key: its default, the rule its values follow (Settings.vet) and its docs. A default is a
// value or a list (a tree of keys is several Keys) and passes its own rule.
QtObject {
    required property string key
    // The default (`default` is a QML keyword)
    property var value
    property list<string> oneOf
    property var min
    property var max
    property bool integer
    // The kind of an array's items (else the kind of the default's first item)
    property string element
    property bool nonEmpty
    property bool color
    // A RegExp, and how a warning names it
    property var pattern
    property string hint
    // Names from a Settings.sets set ("views", "barParts"); others are dropped with a warning
    property string among
    // With among: the item field that holds the name
    property string field
    // function(item) -> what is wrong with an item, or ""; one bad item drops the whole array
    property var each
    // function(array) -> what is wrong across items, or ""; runs after `each` passed
    property var whole
    property string unit
    // The page stepper's step; 0: 1 for a whole number, else 0.1
    property real step
    property string label
    // What the key does, in Markdown: its description, read here in the source (the settings page shows
    // `label` and the key path); lines after the first (joined by "\n") are a code block
    property string doc
    // Under its group's closed Advanced row on the settings page (search still finds it)
    property bool advanced
    // The page shows the value times `factor` in `unit`, stepped by `step`:
    // ({ unit: "%", factor: 100, step: 5 }) shows a fraction as a percent
    property var shownAs
    // { key, value | not | has, hide, text }: what another key must hold for this one to matter. The page
    // greys the row meanwhile with `text` (else "Needs <label>"), or hides it with `hide`; files still
    // take the key.
    property var needs
    // Settings files only: the page and overrides.json can't change it (a key that would lock the page
    // out)
    property bool fileOnly
    // No key holds a secret. One that ever does needs a `secret` field first: masked on the settings page,
    // never copied, refused by `settings set`.
}

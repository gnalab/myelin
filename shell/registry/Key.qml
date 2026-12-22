pragma ComponentBehavior: Bound

import QtQuick

// One settings key: its default, the rule its values follow and its docs, in
// one place. The core lists its keys in CoreSettings, a module in its
// manifest (ModuleSpec.settings; each sits under one of the module's
// prefixes or bar.<one of its bar parts>). Settings checks a value against
// the rule fields (Settings.vet); a default is a value or a list (a tree of
// keys is several Keys) and passes its own rule.
QtObject {
    // The key's path, e.g. "clipboard.max"
    required property string key
    // Its default (`default` is a QML keyword)
    property var value
    // The allowed strings
    property list<string> oneOf
    // The smallest and the largest number
    property var min
    property var max
    // Whole numbers only
    property bool integer
    // The kind of an array's items (else the kind of the default's first item)
    property string element
    // An array needs at least one item
    property bool nonEmpty
    // A colour Qt can read
    property bool color
    // A string format (a RegExp), and how to name it in a warning
    property var pattern
    property string hint
    // An array of names from a set Settings knows (Settings.sets: "views",
    // "barParts"); a name outside it is left out with a warning
    property string among
    // With among: the field of each item (an object) that holds the names
    property string field
    // function(item) giving what is wrong with one array item, or "" (one bad
    // item drops the whole array)
    property var each
    // function(array) giving what is wrong across its items, or "" (runs
    // once every item passed `each`)
    property var whole
    // The unit a number is in (the settings page's stepper shows it)
    property string unit
    // How far the settings page's stepper moves a number; 0: 1 for a whole
    // number, else 0.1
    property real step
    // The settings page's name for it
    property string label
    // What it does, in Markdown: the README's key reference is generated
    // from it ("- `key`: " and the doc; nix/settings-check/docs.py), and
    // the settings page shows it. Lines
    // after the first (joined by "\n") are kept as they are (a code block).
    property string doc
    // Under its group's Advanced row on the settings page, closed until
    // opened (search finds it all the same); a key most people never touch
    property bool advanced
    // How the settings page shows a number, when not as the file holds it:
    // { unit, factor, step }: the value times `factor` in `unit`, stepped
    // and typed by `step` in that unit; min and max shown the same way.
    // Seconds as minutes: ({ unit: "min", factor: 1 / 60, step: 1 }); a
    // fraction as a percent: ({ unit: "%", factor: 100, step: 5 })
    property var shownAs
    // The key that has to hold a value for this one to do anything:
    // { key, value | not | has, hide, text }: `value` the value it needs,
    // `not` one it must not have, `has` an item its list must hold
    // (exactly one of the three). The settings page greys the row while it
    // isn't so, with `text` (else "Needs <the other key's label>") in place
    // of the key path; with `hide` it leaves the row out instead. The files
    // take the key all the same. Settings checks that the key exists.
    property var needs
    // Taken from the settings files only: the settings page shows it but
    // never changes it, and overrides.json can't set it (a key that would
    // lock the page out)
    property bool fileOnly
    // No key holds a secret. One that ever does needs a `secret` field first:
    // masked on the settings page, never copied, refused by `settings set`.
}

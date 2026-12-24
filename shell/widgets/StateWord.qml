pragma ComponentBehavior: Bound

import QtQuick

// A state as a word in its tone ("reachable" good, "down" bad): a header's or a row's end value, never cut.
// Pill is the same word in a pill.
Label {
    textFormat: Text.PlainText
    role: "strong"
    fit: "value"
}

pragma ComponentBehavior: Bound

import QtQuick

// Base of a bar part (registry/BarParts.qml): a part is as big as what it draws; naturalWidth is what it
// would draw with room enough.
Item {
    // False takes no room (no battery, no workspaces, an empty tray)
    property bool shown: true
    // The folding part's room in its zone; -1: it doesn't fold here
    property real room: -1
    // How many items the folding part draws
    property int count: 0
    // What Zone.room leaves it after the other parts as drawn; only a part that gives way reads it (the
    // clock elides to it)
    property real maxWidth: Infinity
    // The bar's room and the folding count this, never the width it gives way to
    property real naturalWidth: implicitWidth
}

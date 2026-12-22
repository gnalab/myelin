pragma ComponentBehavior: Bound

import QtQuick

// A bar part, the core's (BarParts) or a module's; bar.left, bar.center and bar.right take its name.
QtObject {
    required property string name
    // Default zone: "left", "center", "right" or "backdrop" (behind the zones; one part at most)
    property string zone
    // Lowest first
    property int order
    // A divider sets it apart from the others
    property bool status
    // Folds into a `+n` chip when the bar has no room
    property bool folds
}

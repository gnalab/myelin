pragma ComponentBehavior: Bound

import QtQuick

// A bar part, the core's (BarParts) or a module's; bar.left, bar.center and bar.right take its name.
QtObject {
    required property string name
    // A module part's view type, a .qml file in the module's folder (tools/modulelist.py lists it in
    // modulelist/); the core's parts have none (BarView draws them)
    property string view
    // Default zone: "left", "center", "right" or "backdrop" (behind the zones; one part at most)
    property string zone
    // Lowest first
    property int order
    // A divider sets it apart from the others
    property bool status
    // Folds into a `+n` chip when the bar has no room
    property bool folds
}

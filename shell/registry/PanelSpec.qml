pragma ComponentBehavior: Bound

import QtQuick

// A module's panel: one island view with its dock icon, on while its module is.
QtObject {
    // For `island open` and dock.sections; a taken id leaves the panel out
    required property string name
    property string title
    property string icon
    // Its view's type, a .qml file in the module's folder (tools/modulelist.py lists it in modulelist/)
    property string view
    // One of Views.groups, or "" for none
    property string group
    // Lowest first
    property int order
}

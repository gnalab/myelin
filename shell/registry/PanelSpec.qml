pragma ComponentBehavior: Bound

import QtQuick

// A panel a module brings: one island view, its dock icon and its place in the
// dock. It is on while its module is (`<module>.enable`).
QtObject {
    // Its id for `island open` and dock.sections: no core view's and no
    // other panel's (Views leaves such a panel out)
    required property string name
    // The name the user sees
    property string title
    // The Lucide name of its dock icon
    property string icon
    // Its section in the default dock (one of Views.groups), or "" for none
    property string group
    // Its place within that section, lowest first
    property int order
}

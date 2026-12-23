pragma ComponentBehavior: Bound

import Quickshell

// One DBusMenu level (an item's menu or a submenu entry). While set the app is told the menu shows and
// `entries` follow it; the first arrive a moment later.
QsMenuOpener {
    // qmllint disable missing-property
    readonly property var entries: children.values
    // qmllint enable missing-property
}

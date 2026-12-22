pragma ComponentBehavior: Bound

import Quickshell

// One DBusMenu level: `menu` is an item's menu or a submenu entry. While set the app is told the
// menu shows and `entries` follow it; the first ones arrive a moment later. The gallery fixture
// replaces this file.
QsMenuOpener {
    // qmllint disable missing-property
    readonly property var entries: children.values
    // qmllint enable missing-property
}

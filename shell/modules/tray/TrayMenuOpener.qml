pragma ComponentBehavior: Bound

import Quickshell

// One level of a tray item's menu as it comes over D-Bus (DBusMenu):
// `menu` is the item's menu handle, or an entry with a submenu (a
// QsMenuEntry is a menu handle too); `entries` its entries (QsMenuEntry), as
// a list. While `menu` is set the app is told the menu shows (AboutToShow)
// and the entries follow its changes; the first ones come a moment later
// (the layout is asked for then). TrayMenu reads it; the gallery's fixture
// replaces this file (plain entry objects).
QsMenuOpener {
    // qmllint disable missing-property
    readonly property var entries: children.values
    // qmllint enable missing-property
}

import QtQuick

// Gallery fixture for modules/tray/TrayMenuOpener.qml: the fixture's menus
// are plain entries (Tray.qml's fixture): an item's `menu` is its list of
// entries (a JS array, or a list once it went through a model), an entry's
// `children` its submenu's.
QtObject {
    property var menu: null
    readonly property var entries: menu === null ? [] : menu.children !== undefined ? menu.children : Array.from(menu)
}

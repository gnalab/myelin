pragma ComponentBehavior: Bound

import QtQuick

// Gallery fixture for modules/tray/TrayMenuOpener.qml: the fixture's menus
// are plain entries (Tray.qml's fixture): an item's `menu` is its list of
// entries (a JS array, or a list once it went through a model), an entry's
// `children` its submenu's. While Tray.menusPending is on (tests: an app
// slow to answer), `entries` stay as they were until Tray.feedMenus().
QtObject {
    id: root

    property var menu: null
    property var entries: []

    function update(): void {
        entries = menu === null ? [] : menu.children !== undefined ? menu.children : Array.from(menu);
    }

    onMenuChanged: if (!Tray.menusPending)
        update()
    Component.onCompleted: if (!Tray.menusPending)
        update()

    readonly property Connections fed: Connections {
        target: Tray

        function onMenusFed(): void {
            root.update();
        }
    }
}

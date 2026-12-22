pragma ComponentBehavior: Bound

import QtQuick

// Gallery fixture for TrayMenuOpener.qml: `menu` is a plain entry list (array, or a list after a
// model), an entry's `children` its submenu. While Tray.menusPending, `entries` wait for
// Tray.feedMenus().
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

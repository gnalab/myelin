pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.controls
import qs.island
import qs.patterns
import qs.theme

// Tray: the tray items the bar has no room for (its +n chip opens this;
// with no tray on the bar, all of them), one row each with the app's icon
// and name; a panel like every other (Theme.panelWidth), with no dock item
// and so no tab. A click closes the island, then activates the item (an
// item that is only a menu opens its menu instead); a middle click closes,
// then secondary-activates; a right click or the row's menu button opens
// the item's own menu (TrayMenu: the island's Menu under the row, its end
// on the row's end, where the button is). Items come as they are (var):
// Tray.qml answers what they are.
PanelView {
    id: root

    readonly property var items: Tray.shown.slice(IslandState.barFoldCount)

    // The menu of the listed item `id` (as its menu button opens it)
    function openMenu(id: string): void {
        const i = items.findIndex(t => t.id === id);
        if (i < 0)
            return;
        list.reveal(i, false);
        const row = list.itemAtIndex(i);
        // A row's own function (itemAtIndex is typed Item)
        // qmllint disable missing-property
        if (row)
            row.openMenu();
        // qmllint enable missing-property
    }

    EmptyState {
        visible: root.items.length === 0
        text: "Nothing hidden in the tray"
    }

    // Rows stay while the list changes, so an open menu stays open
    ListBox {
        id: list

        visible: root.items.length > 0
        values: root.items

        delegate: ItemRow {
            id: row

            required property var modelData

            // The island closes first, then the app acts (a window it
            // raises gets the focus back from the island)
            function activate(): void {
                IslandState.close();
                modelData.activate();
            }
            function secondaryActivate(): void {
                IslandState.close();
                modelData.secondaryActivate();
            }
            function openMenu(): void {
                menu.open();
            }

            width: list.width
            title: Tray.nameOf(modelData)
            onClicked: modelData.onlyMenu ? openMenu() : activate()
            onSecondaryClicked: button => button === Qt.MiddleButton ? secondaryActivate() : openMenu()

            lead: IconImage {
                implicitSize: Theme.trayIconSize
                source: row.modelData.icon
                asynchronous: true
            }

            // Asks for attention: the accent dot, as on the bar
            tag: Rectangle {
                visible: Tray.needsAttention(row.modelData)
                implicitWidth: Theme.attentionDot
                implicitHeight: Theme.attentionDot
                radius: Theme.attentionDot / 2
                color: Theme.accentInk
            }

            actions: IconButton {
                visible: row.modelData.hasMenu
                icon.name: "ellipsis"
                name: "Menu"
                onClicked: row.openMenu()
            }

            TrayMenu {
                id: menu

                item: row.modelData
                anchorItem: row
                align: "end"
            }
        }
    }
}

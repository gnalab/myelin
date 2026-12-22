pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets

import qs.controls
import qs.island
import qs.patterns
import qs.theme

// Tray panel: the items the bar has no room for (all without a tray on the bar), no dock item.
// Click activates (onlyMenu items open their menu), middle click secondary-activates, right click
// or the menu button opens TrayMenu at the row's end.
PanelView {
    id: root

    readonly property var items: Tray.shown.slice(IslandState.barFoldCount)

    // No keys of its own: the key help lists the shared ones
    helpQuestion: true
    helpClosesOnly: true
    onActiveChanged: {
        if (active) {
            hideHelp();
            forceActiveFocus();
        }
    }
    Keys.onPressed: event => {
        event.accepted = root.helpKey(event, true);
    }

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

            // Close first so a window the app raises gets the focus back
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

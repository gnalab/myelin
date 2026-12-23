pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

import qs.lib
import qs.services

import "TrayItems.js" as TrayItems

// Status notifier items. Views ask this file (needsAttention, nameOf, detailOf), so they need no SystemTray
// import. Only module files read it: reading SystemTray registers the shell as tray host until restart.
Singleton {
    id: root

    // qmllint disable missing-property
    readonly property list<SystemTrayItem> items: SystemTray.items.values
    // qmllint enable missing-property

    readonly property var shown: TrayItems.visible(items, Settings.values.tray.hide)

    function needsAttention(item: var): bool {
        return item.status === Status.NeedsAttention;
    }

    function nameOf(item: var): string {
        return TrayItems.name(item, Markup.firstLine);
    }

    function detailOf(item: var): string {
        return TrayItems.detail(item, Markup.firstLine);
    }

    function list(): string {
        return Array.from(items).map(i => i.id + "\t" + i.title).join("\n");
    }
}

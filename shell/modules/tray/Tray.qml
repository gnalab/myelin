pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

import qs.lib
import qs.services

import "../../lib/Hide.js" as Hide

// Status notifier items. Views ask this file about items (needsAttention, nameOf, detailOf) so
// they need no SystemTray import (the gallery fixture replaces it). Only module files read it:
// reading SystemTray registers the shell as tray host until the shell restarts.
Singleton {
    id: root

    // qmllint disable missing-property
    readonly property list<SystemTrayItem> items: SystemTray.items.values
    // qmllint enable missing-property

    readonly property var shown: visibleOf(items, Settings.values.tray.hide)

    // Items whose id or title (any case) is not in `hide`. `all` is var: the typed list has no
    // JS array methods for the linter.
    function visibleOf(all: var, hide: var): var {
        // Nothing hidden: don't read titles (a title change would rebuild every icon and close
        // an open tray menu)
        if (hide.length === 0)
            return Array.from(all);
        return Array.from(all).filter(i => !Hide.named(hide, [i.id, i.title]));
    }

    function needsAttention(item: var): bool {
        return item.status === Status.NeedsAttention;
    }

    function nameOf(item: var): string {
        return item.title || Markup.firstLine(item.tooltipTitle) || item.id;
    }

    // Tooltip description, else a tooltip title that differs from nameOf()
    function detailOf(item: var): string {
        const line = Markup.firstLine(item.tooltipDescription);
        if (line !== "")
            return line;
        const titleLine = Markup.firstLine(item.tooltipTitle);
        return titleLine !== nameOf(item) ? titleLine : "";
    }

    function list(): string {
        return Array.from(items).map(i => i.id + "\t" + i.title).join("\n");
    }
}

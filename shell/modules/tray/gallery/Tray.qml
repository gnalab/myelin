pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.lib
import qs.services

import "../../lib/Hide.js" as Hide

// Gallery fixture for Tray.qml: the world's items as plain objects { id, title, icon, status
// ("passive", "active", "attention"), tooltipTitle, tooltipDescription, hasMenu, onlyMenu, menu };
// `menu` is a list of { text, icon, enabled, separator, check ("checkbox", "radio"), checked,
// children }. Item and entry actions only record into `calls`.
Singleton {
    id: root

    // Oldest first: { fn, args }, args starting with the item id (entries: "triggered", [id, text])
    property var calls: []

    function called(fn: string, args: var): void {
        calls = Fixture.called(calls, fn, args);
    }

    // Tests: menus get their entries only at feedMenus(), like a slow app
    property bool menusPending: false

    signal menusFed

    function feedMenus(): void {
        menusPending = false;
        menusFed();
    }

    // World entries -> QsMenuEntry-shaped objects for item `id`
    function entriesOf(id: string, list: var): var {
        return (list ?? []).map(e => ({
                    text: e.text ?? "",
                    icon: e.icon ? "file://" + e.icon : "",
                    enabled: e.enabled ?? true,
                    isSeparator: e.separator ?? false,
                    buttonType: e.check === "checkbox" ? 1 : e.check === "radio" ? 2 : 0,
                    checkState: e.checked ? Qt.Checked : Qt.Unchecked,
                    hasChildren: (e.children ?? []).length > 0,
                    children: root.entriesOf(id, e.children),
                    triggered: () => root.called("triggered", [id, e.text ?? ""])
                }));
    }

    readonly property var items: (Fixture.world.tray ?? []).map(t => ({
                id: t.id,
                title: t.title,
                status: t.status ?? "active",
                tooltipTitle: t.tooltipTitle ?? "",
                tooltipDescription: t.tooltipDescription ?? "",
                icon: "file://" + t.icon,
                onlyMenu: t.onlyMenu ?? false,
                hasMenu: t.hasMenu ?? t.menu !== undefined,
                menu: t.menu === undefined ? null : root.entriesOf(t.id, t.menu),
                activate: () => root.called("activate", [t.id]),
                secondaryActivate: () => root.called("secondaryActivate", [t.id]),
                scroll: (delta, horizontal) => root.called("scroll", [t.id, delta, horizontal])
            }))

    // Same filter as the real one (tray.hide)
    readonly property var shown: visibleOf(items, Settings.values.tray.hide)

    function visibleOf(all: var, hide: var): var {
        if (hide.length === 0)
            return Array.from(all);
        return Array.from(all).filter(i => !Hide.named(hide, [i.id, i.title]));
    }

    function needsAttention(item: var): bool {
        return item.status === "attention";
    }

    function nameOf(item: var): string {
        return item.title || Markup.firstLine(item.tooltipTitle) || item.id;
    }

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

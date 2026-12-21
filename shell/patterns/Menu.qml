pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

import qs.theme

// A list to pick one thing from, opened by a chip, a right click or a menu
// button: a small island of its own over the panel (the island's surface,
// corners and outline; its shadow with `shadow`), its rows Theme.menuPadding
// in from its edges, the right padding the scroll lane. Its host places it
// (at `anchor`, what open() got: an item or a rect) and gives it the
// keyboard; it opens with the checked entry current. As tall as its rows up to `maxHeight`, then they
// scroll (ScrollBox); as wide as its widest row up to `maxWidth`.
//
// `entries` are duck-typed (MenuRow): text, icon, enabled, isSeparator,
// isTitle (a title line, such as "Play on" first), checkState, hasChildren,
// detail, dot; a tray's QsMenuEntry objects as they are.
// `childrenOf(e)` gives an entry's submenu entries, `trigger(e)` runs a
// picked one (by default: its own `triggered`, as a QsMenuEntry has).
// `current`: the row the keys and the pointer are on (-1: none).
// pick(i): a submenu entry opens its submenu beside the row (at its right,
// at its left with `openLeft`, one level at a time); any other usable entry
// is triggered, `picked(e)` emitted and the whole menu closed. Separators,
// titles and disabled entries are never current and can't be picked. Keys (press()):
// Up and Down move (no wrap), Enter, Return and Space pick, Right opens a
// submenu, Left and Escape close one level (the open submenu, else the menu).
Item {
    id: root

    readonly property string piece: "Menu"

    property var entries: []
    property int current: -1
    property var childrenOf: e => e?.children ?? []
    property var trigger: e => {
        if (typeof e?.triggered === "function")
            e.triggered();
    }
    property real maxHeight: Infinity
    property real maxWidth: Infinity
    property bool openLeft: false
    // The room above its top and below it (its host's surface): a submenu
    // moves up to stay inside, never past the top
    property real roomAbove: Infinity
    property real roomBelow: Infinity
    // The island's shadow under it (its host says whether the island has
    // one: island.shadow)
    property bool shadow: false
    readonly property var anchor: own.anchor
    readonly property bool shown: own.shown
    // The open submenu (a Menu), else null
    readonly property var submenu: own.sub >= 0 ? subLoader.item : null
    // It and its open submenus as one rect, in its own coordinates (for its
    // host: where the input goes)
    readonly property rect span: {
        const sub = submenu;
        if (sub === null || !sub.shown)
            return Qt.rect(0, 0, width, height);
        const s = sub.span;
        const x0 = Math.min(0, subLoader.x + s.x);
        const y0 = Math.min(0, subLoader.y + s.y);
        const x1 = Math.max(width, subLoader.x + s.x + s.width);
        const y1 = Math.max(height, subLoader.y + s.y + s.height);
        return Qt.rect(x0, y0, x1 - x0, y1 - y0);
    }
    readonly property var items: Array.from(entries ?? [])
    // Some row has an icon: every row keeps the lead column
    readonly property bool hasIcons: items.some(e => e?.isSeparator !== true && e?.isTitle !== true && (e?.icon ?? "") !== "")

    signal picked(var entry)

    function usable(i: int): bool {
        const e = items[i];
        return e !== undefined && e !== null && e.isSeparator !== true && e.isTitle !== true && e.enabled !== false;
    }

    function open(anchor: var): void {
        closeSub();
        own.anchor = anchor ?? null;
        current = items.findIndex((e, i) => usable(i) && e.checkState === Qt.Checked);
        own.shown = true;
    }

    function close(): void {
        closeSub();
        own.shown = false;
        current = -1;
    }

    function pick(i: int): bool {
        if (!usable(i))
            return false;
        current = i;
        const e = items[i];
        if (e.hasChildren === true) {
            openSub(i);
            return true;
        }
        const run = root.trigger;
        run(e);
        root.picked(e);
        close();
        return true;
    }

    // The next usable row from `current` in direction `step`; stays put at
    // the end
    function move(step: int): void {
        let i = current < 0 ? (step > 0 ? -1 : items.length) : current;
        for (i += step; i >= 0 && i < items.length; i += step) {
            if (usable(i)) {
                current = i;
                const row = rows.itemAt(i);
                if (row !== null)
                    box.reveal(row, true);
                return;
            }
        }
    }

    function press(key: int): bool {
        const menu = submenu;
        if (menu !== null) {
            const handled = menu.press(key);
            if (submenu !== null && !menu.shown)
                closeSub();
            return handled;
        }
        switch (key) {
        case Qt.Key_Up:
            move(-1);
            return true;
        case Qt.Key_Down:
            move(1);
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            pick(current);
            return true;
        case Qt.Key_Right:
            if (usable(current) && items[current].hasChildren === true)
                openSub(current);
            return true;
        case Qt.Key_Left:
        case Qt.Key_Escape:
            close();
            return true;
        }
        return false;
    }

    function openSub(i: int): void {
        closeSub();
        const row = rows.itemAt(i);
        own.subY = row === null ? 0 : row.mapToItem(root, 0, 0).y - Theme.menuPadding;
        // Made once and kept: a pick in it closes this menu while its own
        // pick() still runs
        if (subLoader.item === null) {
            subLoader.setSource(Qt.resolvedUrl("Menu.qml"));
            const made = own.loaded();
            made.childrenOf = Qt.binding(() => root.childrenOf);
            made.trigger = Qt.binding(() => root.trigger);
            made.maxHeight = Qt.binding(() => root.maxHeight);
            made.maxWidth = Qt.binding(() => root.maxWidth);
            made.openLeft = Qt.binding(() => root.openLeft);
            made.roomAbove = Qt.binding(() => root.roomAbove + subLoader.y);
            made.roomBelow = Qt.binding(() => root.roomBelow - subLoader.y);
            made.shadow = Qt.binding(() => root.shadow);
            made.picked.connect(e => {
                root.picked(e);
                root.close();
            });
        }
        own.sub = i;
        const menu = submenu;
        const of = root.childrenOf;
        menu.entries = of(items[i]);
        menu.open(row);
        if (menu.current < 0)
            menu.move(1);
    }

    function closeSub(): void {
        const menu = submenu;
        own.sub = -1;
        if (menu !== null)
            menu.close();
    }

    visible: shown
    implicitWidth: Math.min(maxWidth, box.implicitWidth + 2 * Theme.menuPadding)
    implicitHeight: Math.min(maxHeight, box.contentHeight + 2 * Theme.menuPadding)

    Keys.onPressed: event => event.accepted = root.press(event.key)

    QtObject {
        id: own

        property bool shown: false
        property var anchor: null
        // The row whose submenu is open, and its top in the menu
        property int sub: -1
        property real subY: 0

        // The Loader's item as the Menu it is (lint knows it as a QObject)
        function loaded(): var {
            return subLoader.item;
        }
    }

    // The island's shadow (its offset, blur and colour, as IslandShape
    // draws it)
    RectangularShadow {
        anchors.fill: parent
        visible: root.shadow
        offset.y: Theme.shadowOffset
        blur: Theme.shadowBlur
        radius: Theme.panelRadius
        color: Theme.shadow
    }

    // The island's outline outside the border (Theme.shadowOutline,
    // transparent in the classic set), as IslandShape draws it
    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        visible: Theme.shadowOutline.a > 0
        radius: Theme.panelRadius + 1
        color: "transparent"
        border.color: Theme.shadowOutline
        border.width: 1
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.panelRadius
        color: Theme.surface
        border.color: Theme.border
        border.width: 1
    }

    ScrollBox {
        id: box

        x: Theme.menuPadding
        y: Theme.menuPadding
        width: root.width - 2 * Theme.menuPadding
        height: root.height - 2 * Theme.menuPadding
        lane: Theme.menuPadding
        ground: Theme.surface

        Repeater {
            id: rows

            model: root.items

            MenuRow {
                required property var modelData
                required property int index

                entry: modelData
                lead: root.hasIcons
                lit: index === root.current
                radius: Math.max(0, Theme.panelRadius - Theme.menuPadding)
                onHovered: {
                    if (root.current !== index && own.sub >= 0)
                        root.closeSub();
                    root.current = index;
                }
                onClicked: root.pick(index)
            }
        }
    }

    // The submenu: beside the row that opened it, its first row level with
    // that row; moved up where it would leave the room below
    Loader {
        id: subLoader

        x: root.openLeft ? -width - Theme.gapSmall : root.width + Theme.gapSmall
        y: Math.max(-root.roomAbove, Math.min(own.subY, root.roomBelow - height))
    }
}

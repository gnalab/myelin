pragma ComponentBehavior: Bound

import QtQuick

import qs.patterns
import qs.services
import qs.theme

// The island's menu (design "General rules" B and J): the one Menu
// IslandState.openMenu() asks for, drawn over the panel as a small island of
// its own, outside the panel's clipped frame. IslandBody holds it as large as
// the island's hit area and in its place, so its coordinates are the hit
// area's (Island.qml's hitArea, at the top of the surface): `box` is where
// the open menus are, for the island's input (Island's mask, the click
// catcher's hole).
//
// Placement: the menu's start on its anchor's start (with the spec's
// `align: "end"` its end on the anchor's end: a menu button at a row's end),
// under it, Theme.gapSmall apart; with no room left under it in the island's surface
// (Theme.surfaceHeight) it opens above the anchor. Never past the surface's
// sides; as tall as its rows up to Theme.panelMaxHeight, then it scrolls; at
// most Theme.panelWidth wide. A submenu opens beside its row, on the left
// where the surface has no room on the right, moved up where it would run
// past the surface's bottom.
//
// While a menu shows it has the keyboard (the item that had it gets it back
// when it closes) and the island's other keys wait (Ctrl+Tab would switch
// the panel under it); a press anywhere else on the island closes it.
Item {
    id: root

    readonly property string piece: "MenuLayer"

    // The open menu (its entries, keys and state)
    readonly property Menu menu: islandMenu
    // The anchor's rect in this layer, taken when the menu opened
    property rect anchorRect: Qt.rect(0, 0, 0, 0)
    // The surface's sides in this layer (the hit area is centred on it)
    readonly property real surfaceLeft: -(Theme.outputWidth - width) / 2
    readonly property real surfaceRight: surfaceLeft + Theme.outputWidth
    // No room under the anchor: the menu opens above it
    readonly property bool turnedUp: anchorRect.y + anchorRect.height + Theme.gapSmall + menu.height > Theme.surfaceHeight
    // The menu and its open submenus, as one rect in this layer; none while
    // no menu shows
    readonly property rect box: menu.shown ? Qt.rect(menu.x + menu.span.x, menu.y + menu.span.y, menu.span.width, menu.span.height) : Qt.rect(0, 0, 0, 0)

    // Opens the menu `spec` describes (IslandState.openMenu): { anchorItem,
    // entries, current, onPick, source, align }
    function open(spec: var): void {
        const a = spec.anchorItem;
        const p = a.mapToItem(root, 0, 0);
        anchorRect = Qt.rect(p.x, p.y, a.width, a.height);
        own.alignEnd = spec.align === "end";
        const source = spec.source ?? null;
        menu.childrenOf = typeof source?.childrenOf === "function" ? source.childrenOf : own.childrenOf;
        menu.trigger = typeof source?.trigger === "function" ? source.trigger : own.trigger;
        own.onPick = typeof spec.onPick === "function" ? spec.onPick : null;
        menu.entries = spec.entries ?? [];
        if (!menu.shown)
            own.back = root.Window.activeFocusItem;
        menu.open(a);
        const current = spec.current ?? -1;
        if (current >= 0 && menu.usable(current))
            menu.current = current;
        menu.forceActiveFocus();
        // The keyboard to the island's monitor (a menu of the hover-opened
        // bar); it goes back when the menu closes
        Focus.island();
    }

    function close(): void {
        if (menu.shown)
            menu.close();
    }

    // The point (in this layer) is on an open menu
    function onMenu(x: real, y: real): bool {
        return x >= box.x && x < box.x + box.width && y >= box.y && y < box.y + box.height;
    }

    QtObject {
        id: own

        // Menu's own ways to a submenu and to run an entry, for a spec
        // whose source has none
        property var childrenOf: null
        property var trigger: null
        property var onPick: null
        // The menu's end on the anchor's end (spec.align "end")
        property bool alignEnd: false
        // The item that had the keyboard before the menu opened
        property Item back: null
    }

    Component.onCompleted: {
        own.childrenOf = menu.childrenOf;
        own.trigger = menu.trigger;
    }
    // An island rebuilt for a new output never shows the old one's menu:
    // it would keep the keyboard, the click catcher and the island held
    Component.onDestruction: IslandState.closeMenu()

    Connections {
        target: IslandState

        function onMenuSpecChanged(): void {
            if (IslandState.menuShown)
                root.open(IslandState.menuSpec);
            else
                root.close();
        }
    }

    // Keys the menu doesn't take go no further while it shows
    Keys.onPressed: event => event.accepted = menu.shown

    // A press on the island off the menu closes it (and does nothing else)
    MouseArea {
        anchors.fill: parent
        enabled: root.menu.shown
        acceptedButtons: Qt.AllButtons
        onPressed: mouse => {
            if (!root.onMenu(mouse.x, mouse.y))
                IslandState.closeMenu();
        }
    }

    Menu {
        id: islandMenu

        x: Math.max(root.surfaceLeft, Math.min(own.alignEnd ? root.anchorRect.x + root.anchorRect.width - width : root.anchorRect.x, root.surfaceRight - width))
        y: root.turnedUp ? Math.max(0, root.anchorRect.y - Theme.gapSmall - height) : root.anchorRect.y + root.anchorRect.height + Theme.gapSmall
        width: implicitWidth
        height: implicitHeight
        maxHeight: Theme.panelMaxHeight
        maxWidth: Theme.panelWidth
        roomAbove: y
        roomBelow: Theme.surfaceHeight - y
        shadow: Settings.values.island.shadow
        openLeft: submenu !== null && x + width + Theme.gapSmall + submenu.width > root.surfaceRight

        onPicked: entry => {
            const pick = own.onPick;
            if (pick !== null)
                pick(entry);
        }
        onShownChanged: {
            if (shown)
                return;
            const back = own.back;
            own.back = null;
            if (back !== null && back.visible)
                back.forceActiveFocus();
            IslandState.closeMenu();
        }
    }
}

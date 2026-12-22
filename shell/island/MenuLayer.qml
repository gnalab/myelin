pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.patterns
import qs.services
import qs.theme

// The island's menu (design "General rules" B and J) on T.Menu: the
// one Menu IslandState.openMenu() asks for, a popup in the island window's
// overlay. Its coordinates are this layer's (the hit area's): `box` is where
// the open menus are, for the island's input (Island's mask, the click
// catcher's hole).
//
// Placement: the menu's start on its anchor's start (with the spec's
// `align: "end"` its end on the anchor's end), under it, Theme.gapSmall
// apart; with no room left under it in the island's surface it opens above
// the anchor. Never past the surface's sides (Qt pushes it in: Menu's
// margins, the window spans the surface); as tall as its rows up to
// Theme.panelMaxHeight, then it scrolls; at most Theme.panelWidth wide.
// Submenus: T.Menu's cascade (beside the row, flipped left, moved up inside
// the window). The popup is modal (no dim): a press anywhere else on the
// island closes it and does nothing else; keys stay with it.
Item {
    id: root

    // The open menu (its entries, keys and state)
    readonly property Menu menu: islandMenu
    // The anchor's rect in this layer, taken when the menu opened
    property rect anchorRect: Qt.rect(0, 0, 0, 0)
    readonly property bool turnedUp: anchorRect.y + anchorRect.height + Theme.gapSmall + menu.height > Theme.surfaceHeight
    // The menu and its open submenus, as one rect in this layer; none while
    // no menu shows
    readonly property rect box: {
        let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
        for (let m = menu; m !== null && m.visible; m = m.submenu) {
            // (the popup's place and size: the binding's triggers)
            void [m.x, m.y, m.width, m.height, m.opened];
            const bg = m.background;
            if (bg === null)
                break;
            const p = bg.mapToItem(root, 0, 0);
            x0 = Math.min(x0, p.x);
            y0 = Math.min(y0, p.y);
            x1 = Math.max(x1, p.x + bg.width);
            y1 = Math.max(y1, p.y + bg.height);
        }
        return x0 === Infinity ? Qt.rect(0, 0, 0, 0) : Qt.rect(x0, y0, x1 - x0, y1 - y0);
    }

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
        own.back = root.Window.activeFocusItem;
        own.backReason = (own.back as T.Control)?.focusReason ?? Qt.OtherFocusReason;
        menu.show(spec.current ?? -1);
        Focus.island();
    }

    function close(): void {
        if (menu.visible)
            menu.close();
    }

    QtObject {
        id: own

        property var childrenOf: null
        property var trigger: null
        property var onPick: null
        property bool alignEnd: false
        // What had the focus when the menu opened, and why it had it
        property Item back: null
        property int backReason: Qt.OtherFocusReason
    }

    Component.onCompleted: {
        own.childrenOf = menu.childrenOf;
        own.trigger = menu.trigger;
    }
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

    Menu {
        id: islandMenu

        x: own.alignEnd ? root.anchorRect.x + root.anchorRect.width - width : root.anchorRect.x
        y: root.turnedUp ? Math.max(0, root.anchorRect.y - Theme.gapSmall - height) : root.anchorRect.y + root.anchorRect.height + Theme.gapSmall
        maxHeight: Theme.panelMaxHeight
        maxWidth: Theme.panelWidth
        shadow: Settings.values.island.shadow

        onPicked: entry => {
            const pick = own.onPick;
            if (pick !== null)
                pick(entry);
        }
        onClosed: {
            // Qt gives the focus back with its popup reason; the reason it
            // had keeps a focus ring shown before shown again
            const back = own.back as T.Control;
            own.back = null;
            if (back !== null && back.activeFocus)
                back.focusReason = own.backReason;
            IslandState.closeMenu();
        }
    }
}

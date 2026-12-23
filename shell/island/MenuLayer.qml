pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.patterns
import qs.services
import qs.theme

// The island's menu (T.Menu), a popup in the island window's overlay, in hit-area coordinates; `box` is
// where the open menus are, for the mask and the click catcher's hole. It opens under its anchor (start on
// start, or end on end with `align: "end"`), above it without room; Qt keeps it inside the surface; as tall
// as its rows up to panelMaxHeight (then it scrolls), at most panelWidth wide. Submenus use T.Menu's
// cascade. Modal (no dim): a press elsewhere on the island only closes it; keys stay with it.
Item {
    id: root

    readonly property Menu menu: islandMenu
    // Taken when the menu opened
    property rect anchorRect: Qt.rect(0, 0, 0, 0)
    readonly property bool turnedUp: anchorRect.y + anchorRect.height + Theme.gapSmall + menu.height > Theme.surfaceHeight
    // The menu and its open submenus as one rect; none while no menu shows
    readonly property rect box: {
        let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
        for (let m = menu; m !== null && m.visible; m = m.submenu) {
            // The binding's triggers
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
        // What had the focus when the menu opened, and why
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
            // Qt gives the focus back with its popup reason; the old reason shows a ring only where one showed
            const back = own.back as T.Control;
            own.back = null;
            if (back !== null && back.activeFocus)
                back.focusReason = own.backReason;
            IslandState.closeMenu();
        }
    }
}

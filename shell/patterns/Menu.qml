pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T

import qs.theme

// The island's menu on Qt's T.Menu (design "General rules" B and J): a popup in its window's overlay
// (Popup.Item), drawn as a small island of its own (the island's surface,
// corners and outline; its shadow with `shadow`), its rows Theme.menuPadding
// in from its edges, the right padding the scroll lane. As tall as its rows
// up to `maxHeight`, then they scroll; as wide as its widest row up to
// `maxWidth`. Keys, hover, submenus (beside their row, flipped left and moved
// up inside the window), Esc and a press outside are T.Menu's.
//
// `entries` are duck-typed (MenuRow): text, icon, enabled, isSeparator,
// isTitle, checkState, hasChildren, detail, dot; a tray's QsMenuEntry objects
// as they are. `childrenOf(e)` gives an entry's submenu entries (asked when
// the submenu opens), `trigger(e)` runs a picked one (by default its own
// `triggered`). A pick calls trigger(e), emits `picked(e)` and closes every
// level. `current` is T.Menu's currentIndex; pick(i) and press(key) do what
// a click on row i and a key do. A popup is no Item: `children` and
// mapToItem() stand in for an item's, for code that walks or maps items
// (tests, the gallery).
T.Menu {
    id: root

    property var entries: []
    property var childrenOf: e => e?.children ?? []
    property var trigger: e => {
        if (typeof e?.triggered === "function")
            e.triggered();
    }
    property real maxHeight: Infinity
    property real maxWidth: Infinity
    property bool shadow: false
    // The entry this menu is the submenu of (null for a top menu)
    property var parentEntry: null
    readonly property bool shown: visible
    readonly property var items: Array.from(entries ?? [])
    // Some row has an icon: every row keeps the lead column
    readonly property bool hasIcons: items.some(e => e?.isSeparator !== true && e?.isTitle !== true && (e?.icon ?? "") !== "")
    // The open submenu, else null
    readonly property var submenu: {
        const s = currentIndex >= 0 ? (itemAt(currentIndex) as T.MenuItem)?.subMenu ?? null : null;
        return s !== null && s.visible ? s : null;
    }

    signal picked(var entry)

    property alias current: root.currentIndex
    readonly property var children: [background, contentItem]

    function mapToItem(item: var, x: real, y: real): point {
        return background.mapToItem(item?.background ?? item, x, y);
    }

    function pick(i: int): bool {
        if (!usable(i))
            return false;
        (itemAt(i) as T.MenuItem).click();
        return true;
    }

    function press(key: int): bool {
        const sub = submenu;
        if (sub !== null)
            return sub.press(key);
        switch (key) {
        case Qt.Key_Up:
        case Qt.Key_Down:
            for (let i = currentIndex + (key === Qt.Key_Up ? -1 : 1); i >= 0 && i < items.length; i += key === Qt.Key_Up ? -1 : 1)
                if (usable(i)) {
                    currentIndex = i;
                    break;
                }
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            pick(currentIndex);
            return true;
        case Qt.Key_Right:
            if (usable(currentIndex) && items[currentIndex].hasChildren === true)
                pick(currentIndex);
            return true;
        case Qt.Key_Left:
            // (Qt: Left closes a submenu; on a top menu it does nothing)
            if (parentEntry !== null)
                close();
            return true;
        case Qt.Key_Escape:
            close();
            return true;
        }
        return false;
    }

    function usable(i: int): bool {
        const e = items[i];
        return e !== undefined && e !== null && e.isSeparator !== true && e.isTitle !== true && e.enabled !== false;
    }

    // Opens with row `current` (default: the checked usable entry) current
    function show(current: int): void {
        open();
        const i = current >= 0 && usable(current) ? current : items.findIndex((e, j) => usable(j) && e.checkState === Qt.Checked);
        currentIndex = i;
    }

    function pickEntry(e: var): void {
        const run = root.trigger;
        run(e);
        root.picked(e);
    }

    // One row per entry; an entry with children gets a submenu (made from
    // this file: a type can't hold itself)
    function rebuild(): void {
        // (no current row while rows go: the list's own current index would
        // move and hand focus to another row)
        currentIndex = -1;
        while (count > 0) {
            const sub = menuAt(0);
            removeItem(itemAt(0));
            sub?.destroy();
        }
        items.forEach((e, i) => {
            if (e?.hasChildren === true) {
                const sub = own.subType.createObject(root, {
                    parentEntry: e
                });
                sub.childrenOf = Qt.binding(() => root.childrenOf);
                sub.trigger = Qt.binding(() => root.trigger);
                sub.maxHeight = Qt.binding(() => root.maxHeight);
                sub.maxWidth = Qt.binding(() => root.maxWidth);
                sub.shadow = Qt.binding(() => root.shadow);
                sub.picked.connect(entry => root.picked(entry));
                root.insertMenu(i, sub);
            } else {
                // Made in the list: T.Menu adds a child of its content item
                // as its next row (and a row with no parent would be the
                // garbage collector's)
                row.createObject(list, {
                    entry: e
                });
            }
        });
        list.currentIndex = currentIndex;
    }

    onItemsChanged: rebuild()
    // The list's current row is the menu's, set (not bound): the list makes
    // its first row current when rows come into an empty list, and that row
    // would take the focus, and with it T.Menu's current index, on open
    onCurrentIndexChanged: {
        list.currentIndex = currentIndex;
        if (currentIndex >= 0)
            list.positionViewAtIndex(currentIndex, ListView.Contain);
    }
    // A submenu asks for its entries as it opens (a tray app learns it shows)
    onAboutToShow: if (parentEntry !== null) {
        const of = root.childrenOf;
        entries = of(parentEntry);
    }
    // A submenu opens with its checked row current, else its first usable
    // one (its rows came in aboutToShow, after T.Menu chose its first item)
    onOpened: if (parentEntry !== null && currentIndex < 0) {
        const i = items.findIndex((e, j) => usable(j) && e.checkState === Qt.Checked);
        currentIndex = i >= 0 ? i : items.findIndex((e, j) => usable(j));
    }

    popupType: T.Popup.Item
    modal: true
    dim: false
    focus: true
    cascade: true
    overlap: -Theme.gapSmall
    // Qt moves the menu (a submenu too) inside its window, whole: never
    // past an edge, never cut to fit
    margins: 0
    padding: Theme.menuPadding
    implicitWidth: Math.min(maxWidth, contentWidth + leftPadding + rightPadding)
    implicitHeight: Math.min(maxHeight, contentHeight + topPadding + bottomPadding)
    // A row made by insertMenu (an entry with a submenu)
    delegate: MenuRow {
        lead: root.hasIcons
        radius: Math.max(0, Theme.panelRadius - Theme.menuPadding)
    }

    QtObject {
        id: own

        readonly property Component subType: Qt.createComponent(Qt.resolvedUrl("Menu.qml"))
    }

    Component {
        id: row

        MenuRow {
            lead: root.hasIcons
            radius: Math.max(0, Theme.panelRadius - Theme.menuPadding)
            onTriggered: root.pickEntry(entry)
        }
    }

    contentItem: ListView {
        id: list

        implicitWidth: {
            let w = 0;
            for (let i = 0; i < root.count; ++i)
                w = Math.max(w, root.itemAt(i)?.implicitWidth ?? 0);
            return w;
        }
        implicitHeight: contentHeight
        model: root.contentModel
        clip: lane.scrolls
        interactive: lane.scrolls
        boundsBehavior: Flickable.StopAtBounds
    }

    background: Item {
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

        // The island's outline outside the border (Theme.shadowOutline)
        Rectangle {
            anchors.fill: parent
            anchors.margins: -1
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

        // Over the list, beside it in the popup (a child of the list would
        // become a menu row): its cut edges' fade and the scroll lane
        Item {
            id: over

            parent: list.parent
            x: list.x
            y: list.y
            width: list.width
            height: list.height
            z: 1

            ScrollFade {
                parent: over
                anchors.fill: parent
                flick: list
                ground: Theme.surface
            }

            ScrollLane {
                id: lane

                flick: list
                edge: parent.width
                lane: Theme.menuPadding
                height: parent.height
            }
        }
    }
}

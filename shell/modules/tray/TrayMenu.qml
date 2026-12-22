pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.island

// A tray item's menu as the island's Menu (IslandState.openMenu). A pick closes the island first,
// then calls the entry's `triggered` (a window it raises gets the focus the island had).
//
// open() requests the entries (they arrive later) and shows the menu once there are some; it
// follows the app's changes while shown. The wish ends when the menu closes, the island changes
// state, another menu opens, or the item goes. Nothing of the menu is logged.
Item {
    id: root

    required property var item
    property Item anchorItem: parent
    property string align: "start"
    readonly property bool shown: IslandState.menuSpec?.source === handlers

    function open(): void {
        if (!item.hasMenu)
            return;
        own.wanted = true;
        if (opener.menu !== item.menu)
            opener.menu = item.menu;
        else if (opener.entries.length > 0)
            show();
    }

    function close(): void {
        own.wanted = false;
        if (shown)
            IslandState.closeMenu();
        else
            Qt.callLater(root.release);
    }

    // Tells the app the menu closed (opener released) and destroys what the menu created
    function release(): void {
        if (own.wanted)
            return;
        opener.menu = null;
        own.made.forEach(o => o.destroy());
        own.made = [];
    }

    // createObject returns a QObject to the linter
    function entriesOf(o: var): var {
        return o.entries;
    }

    function wrap(list: var): var {
        const made = Array.from(list).map(e => entry.createObject(root, {
                    source: e
                }));
        own.made = own.made.concat(made);
        return made;
    }

    function show(): void {
        IslandState.openMenu({
            anchorItem: root.anchorItem,
            align: root.align,
            entries: wrap(opener.entries),
            source: handlers
        });
    }

    // An app entry as a live Menu entry (MenuRow's fields)
    component Entry: QtObject {
        required property var source

        readonly property string text: source?.text ?? ""
        readonly property string icon: source?.icon ?? ""
        readonly property bool enabled: source?.enabled !== false
        readonly property bool isSeparator: source?.isSeparator === true
        readonly property bool hasChildren: source?.hasChildren === true
        // Checked only as a checkbox or a radio button
        readonly property int checkState: (source?.buttonType ?? QsMenuButtonType.None) === QsMenuButtonType.None ? Qt.Unchecked : source?.checkState ?? Qt.Unchecked
    }

    Component {
        id: entry

        Entry {}
    }

    Component {
        id: subOpener

        TrayMenuOpener {}
    }

    QtObject {
        id: own

        property bool wanted: false
        // Created entries and submenu openers
        property var made: []
    }

    // Called by the island's Menu
    QtObject {
        id: handlers

        function childrenOf(e: var): var {
            const o = subOpener.createObject(root, {
                menu: e.source
            });
            own.made = own.made.concat([o]);
            return root.wrap(root.entriesOf(o));
        }

        function trigger(e: var): void {
            const app = e.source;
            IslandState.close();
            if (typeof app?.triggered === "function")
                app.triggered();
        }
    }

    TrayMenuOpener {
        id: opener

        onEntriesChanged: {
            if (!own.wanted)
                return;
            if (entries.length > 0)
                root.show();
            else
                root.close();
        }
    }

    // Release after the closing pick has run
    onShownChanged: if (!shown) {
        own.wanted = false;
        Qt.callLater(root.release);
    }

    // Late entries must not replace another menu or show in another state
    Connections {
        target: IslandState

        function onModeChanged(): void {
            if (!root.shown)
                root.close();
        }

        function onMenuSpecChanged(): void {
            if (IslandState.menuSpec !== null && IslandState.menuSpec.source !== handlers)
                root.close();
        }
    }

    Component.onDestruction: if (shown)
        IslandState.closeMenu()
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.island

// A tray item's own menu as the island's Menu (IslandState.openMenu; design
// "General rules" B), not the toolkit's: the app's entries (TrayMenuOpener)
// as Menu rows, their labels as plain text (the D-Bus menu's mnemonic marks
// dropped), their icons, separators and disabled entries, a check on a
// checked checkbox or radio entry, › on an entry with a submenu, which opens
// beside it. A pick closes the island, then calls the entry's `triggered`
// once (the app's "clicked": it acts, and a window it raises gets the focus
// the island had).
//
// open() asks the app for the entries (they come a moment later) and shows
// the menu once there are some, at `anchorItem` (its end on the anchor's end
// with `align` "end"); while it shows it follows the app: a label, an icon
// or a check changes in place, entries added or removed show it anew. It
// goes when the menu closes (a pick, Esc, a click elsewhere, the island
// changing state, another menu opening) or this item goes; entries that come
// after another menu opened show nothing. Nothing of the menu is logged.
Item {
    id: root

    // The tray item (Tray.qml's): its `menu`
    required property var item
    property Item anchorItem: parent
    property string align: "start"
    // The island's menu is this one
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

    // Not wanted any more: the app is told the menu went (the opener lets
    // go), what the menu made goes
    function release(): void {
        if (own.wanted)
            return;
        opener.menu = null;
        own.made.forEach(o => o.destroy());
        own.made = [];
    }

    // A label as plain text: Quickshell marks a mnemonic ("_File") as
    // "<u>F</u>ile"
    function plain(text: string): string {
        return text.replace(/<\/?u>/g, "");
    }

    // An opener's entries (createObject gives a QObject to the linter)
    function entriesOf(o: var): var {
        return o.entries;
    }

    // A Menu entry for each of the app's `list`, kept until the menu goes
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

    // One of the app's entries as a Menu entry (MenuRow's fields), live
    component Entry: QtObject {
        required property var source

        readonly property string text: root.plain(source?.text ?? "")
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
        // What the menu made: the entries and the submenus' openers
        property var made: []
    }

    // The island's Menu asks these: a submenu's entries (its own opener,
    // which tells the app it shows), and a pick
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

        // The first entries, or entries added or removed while it shows;
        // none left: it closes
        onEntriesChanged: {
            if (!own.wanted)
                return;
            if (entries.length > 0)
                root.show();
            else
                root.close();
        }
    }

    // Closed: let go (after the pick that closed it has run)
    onShownChanged: if (!shown) {
        own.wanted = false;
        Qt.callLater(root.release);
    }

    // Entries that never came don't keep it wanted past the state it was
    // opened in, nor past another menu opening meanwhile (entries that come
    // later would take that menu's place)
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

    // An item that goes away with its menu open doesn't keep the island's
    // menu
    Component.onDestruction: if (shown)
        IslandState.closeMenu()
}

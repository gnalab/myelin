pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// Clipboard: pinned entries, then a Divider and the history, newest first;
// type to search (every word, any case, accents ignored; the section labels
// and the Divider drop and the matched letters light). Each row's lead shows
// its kind, in the lead column: a link, file or text glyph, a colour's
// swatch, an image's thumbnail (the image glyph until it is made), the
// image-off glyph for an image too large to keep (a muted row). The
// selected row (the first on open, then where the keys move it, or the
// pointer moving onto a row: HoverSelect) shows Pin (Unpin) and Remove as
// buttons at the end of its first line, as does a row under the pointer,
// and opens: a text to three lines, an image keeps its first line and shows
// a big picture under it. Enter (or a click) does clipboard.onPick: paste
// into the window below (default) or copy only; Shift+Enter does the other;
// an image too large to keep takes neither. Alt+P pins or unpins (the
// selection follows the pinned entry), Delete at the end of the search text
// removes the entry (the selection moves to the next one). Up/Down
// (wrapping round), Tab/Shift+Tab, Ctrl+J/Ctrl+K, Ctrl+N/Ctrl+P and
// PageUp/PageDown move. Esc empties the field, on an empty one closes
// (island.escape "close": closes at once). F1, or "?" on the empty field,
// shows the keys (PanelView's key help, from `keys`); any key closes it.
// The trash at the field's end clears the history: the first click arms it
// ("Clear history?" for 2 s), the second clears; pinned entries stay. "Not
// recording" in the field while clipboard.watch is off and entries are kept
// (none: "Clipboard history is off" and why in the list's place).
ListPanel {
    id: root

    readonly property var config: Settings.values.clipboard
    readonly property string query: search.text
    readonly property var results: Clipboard.search(query)
    // The selected entry's key, so a refresh (a new copy) keeps the
    // selection on it
    property string selectedKey: ""
    // The key of the entry the selection pinned: selected once the pinned
    // list has it
    property string followKey: ""
    property string lastQuery: ""
    readonly property bool paste: config.onPick === "paste"
    // The keys and what they do, following clipboard.onPick and
    // island.escape; the key help lists them. Read with the key handling
    // below (Field, ListPanel and this view's functions), which it describes.
    keys: [
        {
            keys: "↑ ↓ · Ctrl+J/K",
            text: "Move the selection"
        },
        {
            keys: "PgUp · PgDn",
            text: "Move by a page"
        },
        {
            keys: "Tab · Shift+Tab",
            text: "Move the selection"
        },
        {
            keys: "Enter",
            text: paste ? "Paste into the window" : "Copy"
        },
        {
            keys: "Shift+Enter",
            text: paste ? "Copy" : "Paste into the window"
        },
        {
            keys: "Alt+P",
            text: "Pin or unpin"
        },
        {
            keys: "Delete",
            text: "Remove the entry (at the end of the text)"
        },
        {
            keys: "Esc",
            text: escText
        }
    ]
    helpQuestion: true
    // The island's window has the keyboard (Clipboard waits for it to go
    // before it pastes)
    readonly property bool windowActive: Window.active

    // Copies (and with `withPaste` pastes) the entry; the island closes first,
    // so the keyboard goes back to a window for the paste: the one it was
    // taken from (Compositor.restoreTarget), else the one below
    function pick(entry: var, withPaste: bool): void {
        // An image too large to keep has nothing to copy
        if (!entry || entry.kind === "large")
            return;
        Clipboard.pick(entry, withPaste);
        IslandState.close();
    }

    // Pinning the selected entry moves the selection to its pinned copy
    // (a new key; a short text's history copy is hidden meanwhile)
    function togglePin(entry: var): void {
        if (!entry)
            return;
        if (entry.db === "pinned")
            Clipboard.unpin(entry);
        else
            Clipboard.pin(entry, entry.key === selectedKey ? key => {
                followKey = key;
            } : null);
    }

    // Delete or ×: the entry goes; when it was the selected one, the
    // selection stays at its place, on the next one (onResultsChanged)
    function remove(entry: var): void {
        if (entry)
            Clipboard.remove(entry);
    }

    // The panel's own keys, before the search field's: the key help (F1, or
    // "?" on the empty field), Alt+P
    function ownKeys(event: var): bool {
        if (helpKey(event, query === ""))
            return true;
        if (event.modifiers & Qt.AltModifier && event.key === Qt.Key_P) {
            togglePin(results[selected]);
            return true;
        }
        return false;
    }

    // The first click on the trash: it asks for a second one
    function armClear(): void {
        trash.armed = true;
    }

    // The pointer moved onto row `index` (HoverSelect): selected where it
    // is, the list not scrolled ahead of it (as a move key does)
    function point(index: int): void {
        if (index < 0 || index >= results.length)
            return;
        selected = index;
        selectedKey = results[index].key;
        followKey = "";
    }

    field: search
    listBox: list
    count: results.length
    // The selected row opens (it grows): brought into view once it has
    // (onSelectedChanged), not by select()
    revealLater: true
    wantsKeyboard: true
    onActiveChanged: {
        if (active) {
            trash.armed = false;
            hideHelp();
            selected = 0;
            selectedKey = "";
            followKey = "";
            search.reset();
            list.positionViewAtBeginning();
        }
    }
    // Typing starts at the top. A refresh keeps the selected entry, or the
    // pinned copy it waits for; when the entry is gone (deleted), the
    // selection stays at its place, on the next one.
    onResultsChanged: {
        let i = -1;
        if (search.text !== lastQuery) {
            followKey = "";
            list.positionViewAtBeginning();
        } else {
            i = followKey !== "" ? results.findIndex(e => e.key === followKey) : -1;
            if (i >= 0)
                followKey = "";
            else if (selectedKey !== "") {
                i = results.findIndex(e => e.key === selectedKey);
                if (i < 0)
                    i = Math.min(selected, results.length - 1);
            }
        }
        lastQuery = search.text;
        selected = Math.max(0, i);
        selectedKey = results.length > 0 ? results[selected].key : "";
    }
    // A move: brought into view with the rows past it (the last call of a
    // turn sets reveal's argument)
    onSelectedByKeys: {
        selectedKey = results[selected].key;
        followKey = "";
        Qt.callLater(reveal, true);
    }
    onSelectedChanged: Qt.callLater(reveal, false)
    onSelectedKeyChanged: Qt.callLater(reveal, false)

    Binding {
        target: Clipboard
        property: "viewing"
        value: root.active
    }

    Binding {
        target: Clipboard
        property: "islandFocused"
        value: root.windowActive
    }

    Field {
        id: search

        glyph: Icons.search
        underline: true
        listKeys: true
        placeholder: "Search clipboard"
        // Over kept entries only; with none the list says the history is off
        note: !root.config.watch && Clipboard.entries.length + Clipboard.pinned.length > 0 ? "Not recording" : ""
        keyFilter: event => root.ownKeys(event)
        onAccepted: root.pick(root.results[root.selected], root.paste)
        onShiftAccepted: root.pick(root.results[root.selected], !root.paste)
        onDeleteItem: root.remove(root.results[root.selected])

        // Gone while the history is empty (pinned entries stay anyway)
        trailing: IconButton {
            id: trash

            visible: Clipboard.entries.length > 0
            icon: Icons.trash2
            name: "Clear history"
            confirm: true
            confirmText: "Clear history?"
            onClicked: Clipboard.clearHistory()
        }
    }

    EmptyState {
        visible: root.results.length === 0
        text: root.query !== "" ? "No entries match" : root.config.watch ? "Nothing copied yet" : "Clipboard history is off"
        reason: root.query === "" && !root.config.watch ? "Copied text isn't kept" : ""
    }

    // Entries keep their objects across refreshes while unchanged, so their
    // rows (and thumbnails) stay
    ListBox {
        id: list

        values: root.results
        visible: root.results.length > 0

        HoverSelect {
            listView: list
            onPicked: index => root.point(index)
        }

        delegate: Item {
            id: cell

            required property var modelData
            required property int index

            readonly property bool pinned: modelData.db === "pinned"
            readonly property string kind: Clipboard.kindOf(modelData)
            readonly property bool selected: index === root.selected
            // Only the selected row opens; a placeholder has nothing to show
            readonly property bool expanded: selected && kind !== "large"
            // A label over the first pinned row, and over the first history
            // row when pinned ones are above it (a Divider over it); none
            // while searching
            readonly property string section: root.query !== "" ? "" : index === 0 ? (pinned ? "Pinned" : "") : root.results[index - 1]?.db !== modelData.db ? "History" : ""
            readonly property string thumbnail: Clipboard.thumbnails[modelData.key] ?? ""
            readonly property string thumbnailUrl: thumbnail !== "" ? "file://" + thumbnail : ""
            readonly property var lit: root.query !== "" ? Clipboard.ranges(modelData, root.query) : []
            // The kind's glyph; none for a colour (its swatch) and an image
            // with its thumbnail
            readonly property string glyph: kind === "link" ? Icons.link : kind === "file" ? Icons.file : kind === "large" ? Icons.imageOff : kind === "image" ? (thumbnail === "" ? Icons.image : "") : kind === "colour" ? "" : Icons.text

            width: list.width
            implicitHeight: column.implicitHeight

            Component.onCompleted: if (modelData.kind === "image")
                Clipboard.requestThumbnail(modelData)

            ColumnLayout {
                id: column

                width: parent.width
                spacing: 0

                // Between Pinned and History
                Divider {
                    visible: cell.section === "History"
                }

                Section {
                    visible: cell.section !== ""
                    title: cell.section
                }

                ItemRow {
                    selected: cell.selected
                    expanded: cell.expanded
                    title: cell.modelData.text
                    titleMatches: cell.lit
                    // A path keeps its start and its file name
                    titleElide: cell.kind === "file" ? Text.ElideMiddle : Text.ElideRight
                    // An image too large to keep: no data to show or take
                    muted: cell.kind === "large"
                    media: cell.kind === "image" ? preview : null
                    onClicked: root.pick(cell.modelData, root.paste)

                    // In the lead column, also while open (the first line
                    // stays); a thumbnail as wide as the column, in a
                    // thumbnail's shape
                    lead: Item {
                        implicitWidth: Theme.rowIconSize
                        implicitHeight: Theme.rowIconSize

                        Icon {
                            anchors.centerIn: parent
                            visible: cell.glyph !== ""
                            width: Theme.iconMedium
                            height: Theme.iconMedium
                            path: cell.glyph !== "" ? cell.glyph : Icons.text
                            color: Theme.inkMuted
                        }

                        Swatch {
                            anchors.centerIn: parent
                            visible: cell.kind === "colour"
                            color: cell.modelData.swatch !== "" ? cell.modelData.swatch : "transparent"
                        }

                        Picture {
                            anchors.centerIn: parent
                            visible: cell.kind === "image" && cell.thumbnail !== ""
                            width: Theme.rowIconSize
                            height: Math.round(Theme.rowIconSize * Theme.thumbHeight / Theme.thumbWidth)
                            size: "small"
                            source: visible ? cell.thumbnailUrl : ""
                        }
                    }

                    actions: [
                        Button {
                            icon: cell.pinned ? "" : Icons.pin
                            text: cell.pinned ? "Unpin" : "Pin"
                            onClicked: root.togglePin(cell.modelData)
                        },
                        IconButton {
                            icon: Icons.x
                            name: "Remove"
                            onClicked: root.remove(cell.modelData)
                        }
                    ]
                }
            }

            // The open image row's picture, under its first line from the
            // text's edge: as high as Theme.previewHeight, as wide as the
            // image's shape asks, a large picture's corners
            Component {
                id: preview

                Picture {
                    implicitWidth: Math.round(Theme.previewHeight * cell.modelData.w / Math.max(1, cell.modelData.h))
                    implicitHeight: Theme.previewHeight
                    size: "large"
                    source: cell.thumbnailUrl
                }
            }
        }
    }
}

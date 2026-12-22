pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// The clipboard panel: pinned entries, a Divider, then the history; typing
// searches. The selected row shows Pin and Remove; it opens (its whole text,
// an image's preview) when a key or a click selected it, not the pointer
// passing over it, and only keys and clicks scroll the list to it. keyList
// says what every key does; the trash clears the history after a second
// click.
ListPanel {
    id: root

    readonly property var config: Settings.values.clipboard
    readonly property string query: search.text
    readonly property var results: Clipboard.search(query)
    // Kept across a refresh (a new copy)
    property string selectedKey: ""
    // The pinned copy to select once the pinned list has it
    property string followKey: ""
    property string lastQuery: ""
    // The pointer picked the selection (HoverSelect): its row stays closed, the list stays put
    property bool pointed: false
    readonly property bool paste: config.onPick === "paste"
    // Keep in step with the key handling (Field, ListPanel, this view's functions)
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
    readonly property bool windowActive: Window.active

    // The island closes first, so the keyboard goes back to the window for the paste
    function pick(entry: var, withPaste: bool): void {
        if (!entry || entry.kind === "large")
            return;
        Clipboard.pick(entry, withPaste);
        IslandState.close();
    }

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

    // The selection stays at its place, on the next one (onResultsChanged)
    function remove(entry: var): void {
        if (entry)
            Clipboard.remove(entry);
    }

    function ownKeys(event: var): bool {
        if (helpKey(event, query === ""))
            return true;
        if (event.modifiers & Qt.AltModifier && event.key === Qt.Key_P) {
            togglePin(results[selected]);
            return true;
        }
        return false;
    }

    function armClear(): void {
        trash.armed = true;
    }

    // The pointer's pick: selected where it is, closed; the list doesn't scroll
    function point(index: int): void {
        if (index < 0 || index >= results.length)
            return;
        pointed = true;
        selected = index;
        selectedKey = results[index].key;
        followKey = "";
    }

    // A click on a row: selected and open, then picked
    function clicked(index: int): void {
        point(index);
        pointed = false;
        pick(results[index], paste);
    }

    // reveal(), unless the pointer picked the selection
    function revealSelection(ahead: bool): void {
        if (!pointed)
            reveal(ahead);
    }

    field: search
    listBox: list
    count: results.length
    // Brought into view once it has grown (onSelectedChanged)
    revealLater: true
    wantsKeyboard: true
    onActiveChanged: {
        if (active) {
            trash.armed = false;
            hideHelp();
            pointed = false;
            selected = 0;
            selectedKey = "";
            followKey = "";
            search.reset();
            list.positionViewAtBeginning();
        }
    }
    // A refresh keeps the selected entry (or awaited pinned copy); a deleted one's place keeps the selection
    onResultsChanged: {
        let i = -1;
        if (search.text !== lastQuery) {
            followKey = "";
            pointed = false;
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
    // The last call of a turn sets revealSelection's argument
    onSelectedByKeys: {
        pointed = false;
        selectedKey = results[selected].key;
        followKey = "";
        Qt.callLater(revealSelection, true);
    }
    onSelectedChanged: Qt.callLater(revealSelection, false)
    onSelectedKeyChanged: Qt.callLater(revealSelection, false)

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

        glyph: "search"
        underline: true
        listKeys: true
        placeholder: "Search clipboard"
        note: !root.config.watch && Clipboard.entries.length + Clipboard.pinned.length > 0 ? "Not recording" : ""
        keyFilter: event => root.ownKeys(event)
        onAccepted: root.pick(root.results[root.selected], root.paste)
        onShiftAccepted: root.pick(root.results[root.selected], !root.paste)
        onDeleteItem: root.remove(root.results[root.selected])

        trailing: IconButton {
            id: trash

            visible: Clipboard.entries.length > 0
            icon.name: "trash-2"
            name: "Clear history"
            confirm: true
            confirmText: "Clear history?"
            onConfirmed: Clipboard.clearHistory()
        }
    }

    EmptyState {
        visible: root.results.length === 0
        text: root.query !== "" ? "No entries match" : root.config.watch ? "Nothing copied yet" : "Clipboard history is off"
        reason: root.query === "" && !root.config.watch ? "Copied text isn't kept" : ""
    }

    // Entries keep their objects across refreshes, so rows and thumbnails stay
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
            readonly property bool expanded: selected && !root.pointed && kind !== "large"
            // Labels: Pinned over the first row, History when pinned rows are above; none while searching
            readonly property string section: root.query !== "" ? "" : index === 0 ? (pinned ? "Pinned" : "") : root.results[index - 1]?.db !== modelData.db ? "History" : ""
            readonly property string thumbnail: Clipboard.thumbnails[modelData.key] ?? ""
            readonly property string thumbnailUrl: Paths.url(thumbnail)
            readonly property var lit: root.query !== "" ? Clipboard.ranges(modelData, root.query) : []
            readonly property string glyph: kind === "link" ? "link" : kind === "file" ? "file" : kind === "large" ? "image-off" : kind === "image" ? (thumbnail === "" ? "image" : "") : kind === "colour" ? "" : "text"

            width: list.width
            implicitHeight: column.implicitHeight

            Component.onCompleted: if (modelData.kind === "image")
                Clipboard.requestThumbnail(modelData)

            ColumnLayout {
                id: column

                width: parent.width
                spacing: 0

                Divider {
                    visible: cell.section === "History"
                }

                Section {
                    visible: cell.section !== ""
                    title: cell.section
                }

                ItemRow {
                    hoverSelects: true
                    selected: cell.selected
                    expanded: cell.expanded
                    title: cell.modelData.text
                    titleMatches: cell.lit
                    // A path keeps its start and its file name
                    titleElide: cell.kind === "file" ? Text.ElideMiddle : Text.ElideRight
                    muted: cell.kind === "large"
                    media: cell.kind === "image" ? preview : null
                    onClicked: root.clicked(cell.index)

                    lead: Item {
                        implicitWidth: Theme.rowIconSize
                        implicitHeight: Theme.rowIconSize

                        Icon {
                            anchors.centerIn: parent
                            visible: cell.glyph !== ""
                            width: Theme.iconMedium
                            height: Theme.iconMedium
                            name: cell.glyph !== "" ? cell.glyph : "text"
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
                            width: Theme.thumbWidth
                            height: Theme.thumbHeight
                            size: "small"
                            source: visible ? cell.thumbnailUrl : ""
                        }
                    }

                    actions: [
                        Button {
                            icon.name: cell.pinned ? "pin-off" : "pin"
                            text: cell.pinned ? "Unpin" : "Pin"
                            onClicked: root.togglePin(cell.modelData)
                        },
                        IconButton {
                            icon.name: "x"
                            name: "Remove"
                            onClicked: root.remove(cell.modelData)
                        }
                    ]
                }
            }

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

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.ui.controls
import qs.theme
import qs.ui.widgets

// A panel's header: its parts groupGap apart, then one hairline on its bottom pixel row. The first part is the
// title line (`glyph`, `title` and `status` or `tabs`, `trailing`; shown with a title or tabs) or the panel's
// main control; the children (`parts`) follow in order: a LevelRow, an ItemRow, a ButtonLine, a HeaderLine of
// their own, a Chip. The header lays them out: a Chip or a Field sits on the row inset, as wide as it needs up
// to the line; the other parts span the width and bring their own inset. What ends the header (its last part,
// else the title line) keeps groupGap between its bottom and the line, but a row of text (an ItemRow, a
// LevelRow, a HeaderLine with a title) ends on it; tabs, a control, a ButtonLine keep it. A control part stands
// alone on a line: the form size (Place.js). At least a row high, its parts at its bottom (a row of text is a row
// high itself, so only a short ending moves: the gap under it holds); nothing, and no line, while no part shows.
// `ruled` false (its PanelView's body shows nothing): no line, no gap kept from it, its parts centred in it.
Item {
    id: root

    property string title: ""
    property string status: ""
    property string statusTone: ""
    property string glyph: ""
    property alias glyphColor: titleLine.glyphColor
    property alias tabs: titleLine.tabs
    property alias trailing: titleLine.trailing
    default property list<Item> parts
    readonly property string place: "line"
    readonly property bool titled: title !== "" || titleLine.hasTabs
    // Set by its PanelView, never by a view: the body under it shows something
    property bool ruled: true

    // A control part: on the row inset
    function onInset(p: Item): bool {
        return (p as Chip) !== null || (p as Field) !== null;
    }

    // A row of text, a row high with its own inset: what ends on the line
    function isTextRow(p: Item): bool {
        const line = p as HeaderLine;
        return (p as ItemRow) !== null || (p as LevelRow) !== null || line !== null && !line.hasTabs;
    }

    // Each part's place: the inset of a control, the gap under what ends the header
    function placeParts(): void {
        const last = parts.length - 1;
        for (let i = 0; i <= last; i++) {
            const p = parts[i];
            const inset = onInset(p);
            const ends = i === last;
            p.Layout.leftMargin = Qt.binding(() => inset ? Theme.rowPadding : 0);
            p.Layout.rightMargin = Qt.binding(() => inset ? Theme.rowPadding : 0);
            p.Layout.bottomMargin = Qt.binding(() => ends && root.ruled && !root.isTextRow(p) ? Theme.groupGap : 0);
            if (inset)
                p.Layout.maximumWidth = Qt.binding(() => column.width - 2 * Theme.rowPadding);
        }
        titleLine.Layout.bottomMargin = Qt.binding(() => root.parts.length === 0 && root.ruled && !root.isTextRow(titleLine) ? Theme.groupGap : 0);
    }

    Layout.fillWidth: true
    implicitWidth: column.implicitWidth
    implicitHeight: column.implicitHeight > 0 ? Math.max(Theme.rowHeight, column.implicitHeight) : 0

    Component.onCompleted: placeParts()
    onPartsChanged: placeParts()
    onTitledChanged: placeParts()

    ColumnLayout {
        id: column

        width: root.width
        y: root.ruled ? root.height - height : Math.round((root.height - height) / 2)
        spacing: Theme.groupGap
        data: [titleLine].concat(Array.from(root.parts))
    }

    // The first part while it has a title or tabs (put in the column above)
    HeaderLine {
        id: titleLine

        visible: root.titled
        title: root.title
        status: root.status
        statusTone: root.statusTone
        glyph: root.glyph
    }

    Hairline {
        anchors.bottom: parent.bottom
        width: parent.width
        visible: root.implicitHeight > 0 && root.ruled
    }
}

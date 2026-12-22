pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.patterns
import qs.theme

// Base for the states that open a panel under the bar: optional `header`,
// the body (children) and optional `footer`, between Theme.panelMinHeight
// and panelMaxHeight; past the maximum the body scrolls. The body's lists
// share the room left (ListBox.panelRoom) and unfold into the scroll when
// that doesn't fit; `bodyList` scrolls itself. The view hands every key to
// helpKey() first (F1, `?`: the key help). measure() runs once the layout
// settles, also while hidden; the height never depends on the frame.
IslandView {
    id: root

    property string viewId: ""
    // What its dock icon shows instead of the registry's: { icon, color, count,
    // pulses }, each optional; null: the registry's icon
    property var dockLive: null
    // false: no dock icon; the panel still opens by keybind or IPC
    property bool docked: true
    property Item header: null
    property Item footer: null
    property ListBox bodyList: null
    default property alias content: body.content
    property int padding: Theme.panelPadding
    property alias spacing: body.spacing
    property real headerGap: Theme.bodyGap
    // KeyHelp's rows: { keys, text } or { title }
    property var keys: []
    // `?` opens the key help too (where the view types nothing)
    property bool helpQuestion: false
    readonly property var sharedKeys: [
        {
            keys: "Esc",
            text: "Close"
        },
        {
            keys: "Ctrl+Tab",
            text: "The next panel"
        },
        {
            keys: helpQuestion ? "F1 · ?" : "F1",
            text: "These keys"
        }
    ]
    readonly property var helpRows: keys.concat(sharedKeys.filter(s => !keys.some(k => k.keys === s.keys)))
    readonly property bool helpShown: help.open

    // Header and footer room with their gaps; 0 while hidden by the view. Not
    // item.visible: that reads false while the panel is hidden.
    readonly property real headerRoom: headerSlot.implicitHeight > 0 ? headerSlot.implicitHeight + headerGap : 0
    readonly property real footerRoom: footerSlot.implicitHeight > 0 ? footerSlot.implicitHeight + Theme.bodyGap : 0
    readonly property real bodyRoom: Theme.panelMaxHeight - 2 * padding - headerRoom - footerRoom
    readonly property real naturalHeight: 2 * padding + headerRoom + (help.open ? helpBox.contentHeight : body.contentHeight + footerRoom)
    readonly property bool atMax: naturalHeight > Theme.panelMaxHeight + 0.5
    readonly property ScrollBox bodyScroll: body

    property bool unfolded: false
    // measure() reads visibility; an item of a hidden view reads hidden
    property bool measuring: false

    width: parent ? parent.width : 0
    visible: opacity > 0 || measuring
    implicitHeight: Math.max(Theme.panelMinHeight, Math.min(naturalHeight, Theme.panelMaxHeight))

    function showHelp(): void {
        help.open = true;
    }

    function hideHelp(): void {
        help.open = false;
    }

    // True when the key help took the key
    function helpKey(event: var, question: bool): bool {
        return help.keys(event, question);
    }

    // The pieces of `kind` under `item`, depth first, not inside a list or
    // another piece of that kind
    function piecesIn(item: Item, kind: string): var {
        let out = [];
        for (const c of item.children) {
            const p = c as Item;
            if (!p)
                continue;
            if ((p as ListBox) && kind === "ListBox" || (p as EmptyState) && kind === "EmptyState")
                out.push(p);
            else if (!(p as ListView))
                out = out.concat(piecesIn(p, kind));
        }
        return out;
    }

    function measure(): void {
        if (help.open)
            return;
        body.settle();
        measuring = true;
        const lists = (bodyList ? [bodyList] : piecesIn(body, "ListBox")).filter(l => l.visible);
        const empties = piecesIn(body, "EmptyState").filter(e => e.visible);
        measuring = false;
        let held = 0;
        for (const l of lists)
            held += l.height;
        for (const e of empties)
            held += e.extra;
        const rest = body.contentHeight - held;
        const share = lists.length > 0 ? Math.max(0, Math.floor((bodyRoom - rest) / lists.length)) : Infinity;
        let folded = 0, whole = 0;
        for (const l of lists) {
            folded += l.folded(share);
            whole += l.contentHeight;
        }
        const unfold = bodyList === null && lists.length > 0 && rest + folded > bodyRoom + 0.5;
        const natural = 2 * padding + headerRoom + footerRoom + rest + (unfold ? whole : folded);
        const free = empties.length > 0 ? Math.max(0, Theme.panelMinHeight - natural) : 0;
        unfolded = unfold;
        for (const l of lists) {
            l.panelRoom = share;
            l.unfolded = unfold;
            l.scroller = body;
            l.laneHost = root;
        }
        for (const e of empties)
            e.extra = Math.floor(free / empties.length);
    }

    // A timer of the panel's own, not Qt.callLater: none runs once it is gone
    function remeasure(): void {
        measureLater.restart();
    }

    Timer {
        id: measureLater

        interval: 0
        onTriggered: root.measure()
    }

    Component.onCompleted: remeasure()
    onBodyRoomChanged: remeasure()
    onHelpShownChanged: {
        helpBox.contentY = 0;
        remeasure();
    }

    Connections {
        target: Theme

        function onPanelMinHeightChanged(): void {
            root.remeasure();
        }
    }

    ColumnLayout {
        id: headerSlot

        x: root.padding
        y: root.padding
        width: root.width - 2 * root.padding
        spacing: 0
        data: root.header !== null ? [root.header] : []
    }

    ScrollBox {
        id: body

        x: root.padding
        y: root.padding + root.headerRoom
        width: root.width - 2 * root.padding
        room: root.bodyRoom
        lane: root.padding
        spacing: Theme.panelGap
        visible: !help.open

        onContentHeightChanged: root.remeasure()
    }

    ColumnLayout {
        id: footerSlot

        x: root.padding
        y: body.y + body.height + Theme.bodyGap
        width: root.width - 2 * root.padding
        spacing: 0
        visible: !help.open
        data: root.footer !== null ? [root.footer] : []
    }

    ScrollBox {
        id: helpBox

        x: root.padding
        y: root.padding + root.headerRoom
        width: root.width - 2 * root.padding
        room: root.bodyRoom + root.footerRoom
        lane: root.padding
        visible: help.open

        KeyHelp {
            id: help

            rows: root.helpRows
        }
    }
}

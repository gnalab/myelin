pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.patterns
import qs.theme

// Base for the states that open a panel under the bar: an optional `header`
// (a PanelHeader or the panel's main control), the body (the children, in a
// padded column) and an optional `footer`, Theme.bodyGap apart. The panel is
// as tall as they need, between Theme.panelMinHeight and
// Theme.panelMaxHeight (design "Framework", Panels A); the header and the
// footer keep their height, and past the maximum the body between them is
// the one scroll (a ScrollBox, `bodyScroll`; General rules L).
//
// The body's lists (ListBox, at any depth) share the room the rest of the
// body leaves, each folded to its share (ListBox.panelRoom); when the body
// with its lists folded still doesn't fit (a list's minRows, a tall form),
// the lists unfold into the body's scroll (`unfolded`). `bodyList`: the
// body's one list, a long one (launcher, clipboard, settings): it never
// unfolds, it takes what the rest leaves and scrolls itself. Under a raised
// minimum the content stays at the top and an EmptyState in it fills the
// free room (EmptyState.extra), its lines in the middle.
//
// `keys` are the panel's keys, KeyHelp's rows; the key help lists them
// with the keys every panel shares after them (Esc, Ctrl+Tab, F1; a row of
// the view's own with the same keys says what that key does here instead)
// in place of the body and the footer, under the header (a search field
// stays: typing closes the help and goes on into it), and scrolls past the
// panel's maximum. The view hands each key to helpKey() before it acts on
// it: F1 opens the key help, so does `?` where the view says it types
// nothing (`helpQuestion` says whether `?` can, for its row); while it
// shows any key closes it. showHelp() opens it, hideHelp() closes it;
// `helpShown` says it shows.
//
// The shares, the fold and the free room are measured once the body's
// layout settles (measure()), from heights that don't depend on them: the
// body less its lists and its EmptyStates' extra room, and the lists'
// folded heights; also while the panel is hidden (it is measured before it
// opens), its items' own visibility then read with the panel shown for the
// moment (`measuring`). The panel's height comes from the content alone,
// never from the frame it opens in (IslandBody's frameHeight follows it).
IslandView {
    id: root

    readonly property string piece: "PanelView"

    // Its id in the registry (shell/registry/Views.qml); IslandBody finds
    // the panel of a mode by it
    property string viewId: ""
    // What its dock icon shows of its state, in place of the registry's icon,
    // the dim ink and no count: { path, color, count, pulses }, each
    // optional (path: an Icons property; pulses: counts up to make the
    // count pulse once); null: the registry's icon as it is
    property var dockLive: null
    // false: no dock icon (IslandState.docked); the panel still opens by
    // keybind or IPC
    property bool docked: true
    property Item header: null
    property Item footer: null
    property ListBox bodyList: null
    default property alias content: body.content
    property int padding: Theme.panelPadding
    property alias spacing: body.spacing
    // Between the header and the body (a shared panel's pinned lead brings a
    // Divider of its own instead)
    property real headerGap: Theme.bodyGap
    // The panel's keys: { keys, text } each, or { title } over a group of
    // them (KeyHelp's rows)
    property var keys: []
    // `?` opens the key help too (somewhere the view types nothing), for
    // the F1 row
    property bool helpQuestion: false
    // The keys every panel shares, after the view's own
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
    // What the key help lists: the view's keys, then the shared ones it
    // doesn't list itself
    readonly property var helpRows: keys.concat(sharedKeys.filter(s => !keys.some(k => k.keys === s.keys)))
    readonly property bool helpShown: help.open

    // The header's and the footer's room, their gap to the body included;
    // none while the item is hidden (by its view: its slot's layout skips it)
    // or there is none. Not item.visible: that reads false while the panel
    // is hidden
    readonly property real headerRoom: headerSlot.implicitHeight > 0 ? headerSlot.implicitHeight + headerGap : 0
    readonly property real footerRoom: footerSlot.implicitHeight > 0 ? footerSlot.implicitHeight + Theme.bodyGap : 0
    // The most the body may take
    readonly property real bodyRoom: Theme.panelMaxHeight - 2 * padding - headerRoom - footerRoom
    // As tall as the content wants (its lists as they are now; the key help
    // in place of the body and the footer)
    readonly property real naturalHeight: 2 * padding + headerRoom + (help.open ? helpBox.contentHeight : body.contentHeight + footerRoom)
    // The content is taller than the maximum: the body scrolls
    readonly property bool atMax: naturalHeight > Theme.panelMaxHeight + 0.5
    readonly property ScrollBox bodyScroll: body

    // Measured (measure()): whether the lists unfold into the body
    property bool unfolded: false
    // measure() reads which lists and empty states show: an item of a hidden
    // view reads hidden whatever its own visibility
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

    // A key the view got, before it acts on it; true when the key help took
    // it (KeyHelp.keys): F1, `?` with `question` (the view types nothing
    // now), any key while the help shows
    function helpKey(event: var, question: bool): bool {
        return help.keys(event, question);
    }

    // The pieces under `item` (its children, depth first) that are `kind`;
    // not inside a list (its rows) or inside another piece of that kind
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

    // The lists' shares, their fold and the free room, from the body's
    // layout as it is now (settled first)
    function measure(): void {
        // The body is hidden under the key help: measured once it is back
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
        // The body without its lists and the empty states' extra room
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

    // measure() once the current changes are made (a timer of the panel's
    // own, not Qt.callLater: none runs once the panel is gone)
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

    // The key help, in place of the body and the footer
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

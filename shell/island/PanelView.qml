pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.ui.patterns
import qs.theme

// Base for panel states: optional `header`, the body (each visible child a group: a Divider between two, a
// Section's rows rowGap apart), optional `footer`, between
// Theme.panelMinHeight and panelMaxHeight. The body's lists (ListBox) share the room left
// at rest, each its own `room` (level()): short ones take their items, the rest share what is left in whole
// pixels, the last of them the remainder, so a full panel is exactly panelMaxHeight. While a temporary Box
// shows the rooms stay: the panel grows, then the body scrolls. Every key goes to helpKey()
// first (F1, `?`). measure() runs once the layout settles, also while hidden; the height never depends on
// the frame.
IslandView {
    id: root

    property string viewId: ""
    // The dock icon's { icon, color, count, pulses }, each optional; null: the registry's icon
    property var dockLive: null
    // false: no dock icon; the panel still opens by keybind or IPC
    property bool docked: true
    property Item header: null
    property Item footer: null
    default property alias content: body.content
    property int padding: Theme.panelPadding
    // KeyHelp's rows: { keys, text } or { title }
    property var keys: []
    // `?` opens the key help too (where the view types nothing)
    property bool helpQuestion: false
    // While the key help is open any key only closes it
    property bool helpClosesOnly: false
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

    // 0 while hidden by the view. Not item.visible: that reads false while the panel is hidden.
    // The body (or the key help) shows something: the header's line and groupGap under it
    readonly property bool bodyShown: help.open || body.contentHeight > 0
    readonly property real headerRoom: headerSlot.implicitHeight > 0 ? headerSlot.implicitHeight + (bodyShown ? Theme.groupGap : 0) : 0
    readonly property real footerRoom: footerSlot.implicitHeight > 0 ? footerSlot.implicitHeight + Theme.groupGap : 0
    readonly property real bodyRoom: Theme.panelMaxHeight - 2 * padding - headerRoom - footerRoom
    // At the maximum (a pinned lead section sizes itself in it)
    readonly property real innerMaxHeight: Theme.panelMaxHeight - 2 * padding
    readonly property real naturalHeight: 2 * padding + headerRoom + (help.open ? helpBox.contentHeight : body.contentHeight + footerRoom)
    readonly property bool atMax: naturalHeight > Theme.panelMaxHeight + 0.5
    readonly property ScrollBox bodyScroll: body

    // The room of the last list that scrolls, the most any list got (a list shown inside an open temporary
    // Box takes it); Infinity: not measured yet
    property real listRoom: Infinity
    // The lists measured at rest, whose rooms stay while a temporary Box shows
    property var restLists: []
    // measure() reads visibility; an item of a hidden view reads hidden
    property bool measuring: false
    // The next measure() sets listRoom even while a temporary Box shows
    property bool remeasureRooms: false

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
    function helpKey(event: var, question = helpQuestion): bool {
        return help.keys(event, question);
    }

    function isList(item: Item): bool {
        return (item as ListBox) !== null;
    }

    function isOpenBox(item: Item): bool {
        const box = item as Box;
        return box !== null && box.temporary && box.opened && item.visible;
    }

    // Depth first into `out`: lists (`boxed` ones inside an open temporary Box), open temporary Boxes,
    // EmptyStates; `out.open` when a temporary Box shows, also in a list's rows. Nothing else inside a list.
    function partsIn(item: Item, boxed: bool, out: var): var {
        for (const c of item.children) {
            const p = c as Item;
            if (!p || !p.visible)
                continue;
            if (isList(p)) {
                (boxed ? out.boxed : out.lists).push(p);
                out.open = out.open || boxIn(p);
            } else if ((p as EmptyState) !== null) {
                out.empties.push(p);
            } else if (isOpenBox(p)) {
                out.boxes.push(p);
                out.open = true;
                partsIn(p, true, out);
            } else if ((p as ListView) === null) {
                partsIn(p, boxed, out);
            }
        }
        return out;
    }

    function boxIn(item: Item): bool {
        for (const c of item.children) {
            const p = c as Item;
            if (p && p.visible && (isOpenBox(p) || boxIn(p)))
                return true;
        }
        return false;
    }

    // Each list's room in `free`, in the order of `contents`: a list under an even share of what is left
    // takes its content, the others share the rest in whole pixels and the last of them the remainder, so the
    // rooms of the lists that scroll and the content of the others add up to `free`. A list that fits may
    // grow to the share of those that scroll; with every list fitting, each may grow by what is left.
    function level(contents: var, free: real): var {
        const order = contents.map((c, i) => i).sort((a, b) => contents[a] - contents[b]);
        let left = Math.max(0, free);
        let fits = 0;
        while (fits < order.length && contents[order[fits]] <= left / (order.length - fits) + 0.5) {
            left -= contents[order[fits]];
            fits++;
        }
        if (fits === order.length)
            return contents.map(c => c + left);
        const long = order.slice(fits).sort((a, b) => a - b);
        const share = Math.floor(left / long.length);
        const rooms = contents.map(c => Math.max(c, share));
        for (const i of long)
            rooms[i] = share;
        rooms[long[long.length - 1]] = left - share * (long.length - 1);
        return rooms;
    }

    function measure(): void {
        if (help.open)
            return;
        body.settle();
        measuring = true;
        const parts = partsIn(body, false, {
            lists: [],
            boxed: [],
            boxes: [],
            empties: [],
            open: false
        });
        measuring = false;
        let held = 0;
        for (const l of parts.lists)
            held += l.taken;
        for (const e of parts.empties)
            held += e.extra;
        // Each open box's room as the row it stands for
        const rest = body.contentHeight - held;
        let atRest = rest;
        for (const b of parts.boxes)
            atRest -= b.implicitHeight - b.restRoom;
        // While a temporary Box shows the rooms are kept, the EmptyStates' too
        const atRestNow = !parts.open || remeasureRooms || !isFinite(listRoom);
        const rooms = atRestNow ? level(parts.lists.map(l => l.contentHeight), bodyRoom - atRest) : parts.lists.map(l => restLists.includes(l) ? l.room : listRoom);
        if (atRestNow) {
            listRoom = rooms.length > 0 ? Math.max(...rooms) : bodyRoom - atRest;
            restLists = parts.lists;
        }
        remeasureRooms = false;
        let natural = 2 * padding + headerRoom + footerRoom + rest;
        for (let i = 0; i < parts.lists.length; i++)
            natural += parts.lists[i].heightIn(rooms[i]);
        const free = parts.empties.length > 0 ? Math.max(0, Theme.panelMinHeight - natural) : 0;
        for (let i = 0; i < parts.lists.length; i++)
            parts.lists[i].room = rooms[i];
        for (const l of parts.boxed)
            l.room = listRoom;
        for (const l of parts.lists.concat(parts.boxed)) {
            l.scroller = body;
            l.laneHost = root;
        }
        if (atRestNow)
            for (const e of parts.empties)
                e.extra = Math.floor(free / parts.empties.length);
    }

    // A timer of the panel's own, not Qt.callLater: none runs once it is gone
    function remeasure(): void {
        measureLater.restart();
    }

    // The rooms too while a temporary Box shows
    function remeasureAll(): void {
        remeasureRooms = true;
        remeasure();
    }

    Timer {
        id: measureLater

        interval: 0
        onTriggered: root.measure()
    }

    Component.onCompleted: remeasure()
    onBodyRoomChanged: remeasure()
    onActiveChanged: {
        if (active) {
            hideHelp();
            remeasureAll();
        }
    }
    onHelpShownChanged: {
        helpBox.contentY = 0;
        remeasure();
    }

    Connections {
        target: Theme

        function onPanelMinHeightChanged(): void {
            root.remeasure();
        }

        function onPanelMaxHeightChanged(): void {
            root.remeasureAll();
        }
    }

    Binding {
        target: root.header as PanelHeader
        property: "ruled"
        value: root.bodyShown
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

        // A control standing alone on a body's line takes the form size (Place.js)
        readonly property string place: "line"

        x: root.padding
        y: root.padding + root.headerRoom
        width: root.width - 2 * root.padding
        kind: "body"
        room: root.bodyRoom
        lane: root.padding
        visible: !help.open

        onContentHeightChanged: root.remeasure()
    }

    ColumnLayout {
        id: footerSlot

        x: root.padding
        y: body.y + body.height + Theme.groupGap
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
            closesOnly: root.helpClosesOnly
        }
    }
}

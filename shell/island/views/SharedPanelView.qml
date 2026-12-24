pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.patterns

// A shared panel (registry/Views.qml `shared: true`) the modules fill with sections (PanelSection files,
// held by modulelist/Panels.qml's Repeaters, in the body). The body holds the present sections by `order`,
// its Dividers between them; the first is the lead, and a pinned lead is the header's part (the rest scroll
// under it). It tells each section whether the panel is open (panelActive). Keys are the sections'
// (PanelSection.keys); Tab and Shift+Tab move between sections' `focusTarget` (wrapping), F1 shows the key
// help. It takes the keyboard on open, then hands it to the section a peek's click opened it on
// (IslandState.opening), else the lead.
PanelView {
    id: root

    // Panels.qml's Repeaters go to the body's column
    readonly property Item column: bodyScroll.contentColumn
    readonly property var all: Array.from(head.parts).concat(Array.from(column.children)).filter(c => (c as PanelSection) !== null)
    // By order (on a tie the one listed first)
    readonly property var shown: {
        const keyed = all.filter(s => s.present).map((s, i) => ({
                    s: s,
                    i: i
                }));
        keyed.sort((a, b) => a.s.order - b.s.order || a.i - b.i);
        return keyed.map(k => k.s);
    }
    readonly property PanelSection leadSection: shown.length > 0 ? shown[0] : null
    // Pinned while other sections scroll under it
    readonly property bool leadPinned: leadSection !== null && leadSection.pinned && shown.length > 1
    // Tab stops, in order
    readonly property var stops: shown.filter(s => s.focusTarget !== null)

    // -1: none
    function stopAt(): int {
        for (let item = Window.activeFocusItem; item !== null; item = item.parent) {
            const at = stops.indexOf(item);
            if (at >= 0)
                return at;
        }
        return -1;
    }

    // Tab and Shift+Tab without Ctrl; the rest (Ctrl+Tab, Esc) goes on to the island
    function press(event: var): bool {
        if (helpKey(event))
            return true;
        const tab = event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab;
        if (!tab || event.modifiers & Qt.ControlModifier || stops.length === 0)
            return false;
        const step = event.key === Qt.Key_Backtab || event.modifiers & Qt.ShiftModifier ? -1 : 1;
        const at = stopAt();
        const next = at < 0 ? (step > 0 ? 0 : stops.length - 1) : (at + step + stops.length) % stops.length;
        stops[next].focusTarget.forceActiveFocus(Qt.TabFocusReason);
        return true;
    }

    keys: {
        const keyed = shown.filter(s => s.keys.length > 0);
        const titled = keyed.length > 1;
        const rows = stops.length > 1 ? [
            {
                keys: "Tab · Shift+Tab",
                text: "The next or previous section"
            }
        ] : [];
        for (const s of keyed)
            rows.push(...(titled && s.title !== "" ? [
                    {
                        title: s.title
                    }
                ] : []), ...s.keys);
        return rows;
    }
    Keys.onPressed: event => {
        event.accepted = root.press(event);
    }

    // The pinned lead in the header, the others in the body in order (from the first out of place on, each
    // goes to the body's end), the absent ones hidden there; the lead marked
    function arrange(): void {
        const sections = all;
        const pinned = leadPinned ? [leadSection] : [];
        if (Array.from(head.parts).join() !== pinned.join())
            head.parts = pinned;
        for (const s of sections) {
            if (!pinned.includes(s) && s.parent !== column)
                s.parent = column;
        }
        const inBody = shown.filter(s => !pinned.includes(s));
        const placed = Array.from(column.children).filter(c => inBody.includes(c));
        let k = 0;
        while (k < inBody.length && placed[k] === inBody[k])
            k++;
        for (const s of inBody.slice(k)) {
            s.parent = null;
            s.parent = column;
        }
        for (const s of sections) {
            const at = shown.indexOf(s);
            s.lead = at === 0;
            s.visible = at >= 0;
            s.panelActive = Qt.binding(() => root.active);
        }
    }

    // A turn later: a section moved while `all` is evaluated would change it again (a binding loop), and one
    // moved before its Repeater placed it makes the Repeater warn
    onShownChanged: Qt.callLater(arrange)
    onLeadPinnedChanged: Qt.callLater(arrange)
    onActiveChanged: {
        if (active)
            forceActiveFocus();
        for (const s of all) {
            if (active)
                s.opened();
            else
                s.closed();
        }
        if (active)
            giveKeys(IslandState.opening);
    }

    // To the section `from` names when it shows, else the lead
    function giveKeys(from: var): void {
        const asked = from !== null && from.section !== "" ? shown.find(s => s.objectName === from.section) ?? null : null;
        if (asked !== null)
            asked.takeKeys(from.data);
        else
            leadSection?.takeKeys(null);
    }

    // The pinned lead: the header's part (the header's line under it), set by arrange()
    header: PanelHeader {
        id: head
    }
}

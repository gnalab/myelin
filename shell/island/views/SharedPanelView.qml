pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.patterns

// A shared panel: one the core declares once (registry/Views.qml, `shared:
// true`) and the modules fill with sections (ModuleSpec.sections, each a
// SectionSpec and a file extending PanelSection). nix/modules/gen.py writes
// it into generated/Panels.qml with each section's Repeater inside, on
// while that section's module is, in the modules' folder order; this view
// orders them. It stacks the present sections by `order`, a Divider
// between two, and makes the first the lead. A pinned lead is the panel's
// header (PanelView.header), the Divider under it: at the panel's maximum
// the other sections scroll under it, in the panel's body. It tells each
// section whether the panel is the open one (panelActive) and when it
// opens and closes.
//
// Its keys are its sections' (PanelSection.keys), each group under its
// section's title when more than one section has keys; Tab and Shift+Tab
// move the keyboard to the next or previous section's `focusTarget`
// (round from the last to the first), F1 shows the key help. It takes the
// keyboard when it opens, so its keys and its sections' reach it, then
// hands it to one section (PanelSection.takeKeys): the one a peek's click
// opened it on (IslandState.opening, PeekSpec.section) when that shows,
// else the lead.
PanelView {
    id: root

    // Where the generated Repeaters, and so their sections, go (the
    // children declared below go to PanelView's own: the body)
    default property alias sections: body.data

    // Every section, in the header or the body
    readonly property var all: Array.from(head.children).concat(Array.from(body.children)).filter(c => (c as PanelSection) !== null)
    // The present sections by order (gen.py refuses two of the same order;
    // on a tie the one listed first)
    readonly property var shown: {
        const keyed = all.filter(s => s.present).map((s, i) => ({
                    s: s,
                    i: i
                }));
        keyed.sort((a, b) => a.s.order - b.s.order || a.i - b.i);
        return keyed.map(k => k.s);
    }
    readonly property PanelSection leadSection: shown.length > 0 ? shown[0] : null
    readonly property bool leadPinned: leadSection !== null && leadSection.pinned
    // The pinned lead's place (in the header) and the other sections' (in
    // the body; the Dividers over it)
    readonly property Item headArea: head
    readonly property Item bodyArea: body
    // The shown sections the keyboard goes to (Tab), in order
    readonly property var stops: shown.filter(s => s.focusTarget !== null)
    // A Divider's height, for the layout: never shown, in no layout (and
    // so not in the body)
    readonly property Divider rule: Divider {}
    // Where each shown section starts (the pinned lead at the top of the
    // header, the rest in the body, each after the Divider before it), and
    // the body's height
    readonly property var layout: {
        const tops = [];
        let y = 0;
        for (let k = 0; k < shown.length; k++) {
            if (k === 0 && leadPinned) {
                tops.push(0);
                continue;
            }
            if (k > (leadPinned ? 1 : 0))
                y += rule.implicitHeight;
            tops.push(y);
            y += shown[k].implicitHeight;
        }
        return {
            tops: tops,
            height: y
        };
    }

    // The stop holding the keyboard (-1: none)
    function stopAt(): int {
        for (let item = Window.activeFocusItem; item !== null; item = item.parent) {
            const at = stops.indexOf(item);
            if (at >= 0)
                return at;
        }
        return -1;
    }

    // Tab and Shift+Tab without Ctrl: the next or previous stop; the rest
    // (Ctrl+Tab, Esc) goes on to the island
    function press(event: var): bool {
        if (helpKey(event, false))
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

    // Each section in its place: the pinned lead in the header, the others
    // in the body; the lead marked, the absent ones hidden
    function arrange(): void {
        for (const s of all) {
            const at = shown.indexOf(s);
            const inHead = at === 0 && leadPinned;
            if (s.parent !== (inHead ? head : body))
                s.parent = inHead ? head : body;
            s.lead = at === 0;
            s.visible = at >= 0;
            s.width = Qt.binding(() => s.parent ? s.parent.width : 0);
            s.y = Qt.binding(() => root.layout.tops[root.shown.indexOf(s)] ?? 0);
            s.panelActive = Qt.binding(() => root.active);
        }
    }

    // A turn later: a section moved while `all` is evaluated would change
    // it again (a binding loop), and one moved before its Repeater placed
    // it makes the Repeater warn
    onShownChanged: Qt.callLater(arrange)
    onLeadPinnedChanged: Qt.callLater(arrange)
    onActiveChanged: {
        if (active) {
            hideHelp();
            forceActiveFocus();
        }
        for (const s of all) {
            if (active)
                s.opened();
            else
                s.closed();
        }
        if (active)
            giveKeys(IslandState.opening);
    }

    // The keyboard to the section `from` (IslandState.opening) names when it
    // shows, else to the lead
    function giveKeys(from: var): void {
        const asked = from !== null && from.section !== "" ? shown.find(s => s.objectName === from.section) ?? null : null;
        if (asked !== null)
            asked.takeKeys(from.data);
        else
            leadSection?.takeKeys(null);
    }

    // The pinned lead and, when more sections follow, the Divider under it
    // (in place of the header's gap); nothing without a pinned lead
    header: Item {
        Layout.fillWidth: true
        implicitHeight: root.leadPinned ? root.leadSection.implicitHeight + (root.shown.length > 1 ? root.rule.implicitHeight : 0) : 0

        Item {
            id: head

            width: parent.width
            height: root.leadPinned ? root.leadSection.implicitHeight : 0
        }

        Repeater {
            model: root.leadPinned && root.shown.length > 1 ? 1 : 0

            Divider {
                width: head.width
                y: head.height
            }
        }
    }
    headerGap: 0
    // The body holds one item, the sections' stack
    spacing: 0

    Item {
        Layout.fillWidth: true
        implicitHeight: root.layout.height

        Item {
            id: body

            anchors.fill: parent
        }

        // Apart from the sections: a Divider made while `all` is evaluated
        // would change it again
        Item {
            id: rules

            readonly property int first: root.leadPinned ? 1 : 0

            anchors.fill: parent

            Repeater {
                model: Math.max(0, root.shown.length - 1 - rules.first)

                Divider {
                    required property int index

                    width: rules.width
                    y: (root.layout.tops[index + 1 + rules.first] ?? 0) - implicitHeight
                }
            }
        }
    }
}

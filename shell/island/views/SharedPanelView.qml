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
// between two, and makes the first the lead; a pinned lead sits in the
// header area, above the rest. It tells each section whether the panel is
// the open one (panelActive) and when it opens and closes.
PanelView {
    id: root

    // Where the generated Repeaters, and so their sections, go
    default property alias sections: body.data

    // Every section, in the header area or the body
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
    // The header area (the pinned lead's place) and the body (the other
    // sections; the Dividers over it)
    readonly property Item headArea: head
    readonly property Item bodyArea: body
    // Where each shown section starts (the pinned lead in the header area,
    // the rest in the body, each after the Divider before it), and the
    // body's height
    readonly property var layout: {
        const tops = [];
        let y = 0;
        for (let k = 0; k < shown.length; k++) {
            if (k === 0 && leadPinned) {
                tops.push(0);
                continue;
            }
            if (k > 0)
                y += rule.implicitHeight;
            tops.push(y);
            y += shown[k].implicitHeight;
        }
        return {
            tops: tops,
            height: y
        };
    }

    // Each section in its place: the pinned lead in the header area, the
    // others in the body; the lead marked, the absent ones hidden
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
        for (const s of all) {
            if (active)
                s.opened();
            else
                s.closed();
        }
    }

    // Sections part with Dividers only
    spacing: 0

    Item {
        id: head

        Layout.fillWidth: true
        implicitHeight: root.leadPinned ? root.leadSection.implicitHeight : 0
        visible: root.leadPinned
    }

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

            anchors.fill: parent

            Repeater {
                model: Math.max(0, root.shown.length - 1)

                Divider {
                    required property int index

                    width: rules.width
                    y: (root.layout.tops[index + 1] ?? 0) - implicitHeight
                }
            }
        }
    }

    // A Divider's height, for the layout (never shown)
    Divider {
        id: rule

        visible: false
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import qs.theme
import qs.ui.widgets

import "../../lib/Place.js" as Place

// One of two to four values or views: a track with the chosen segment raised, Theme.formHeight in a form or
// alone on a line, Theme.controlHeight in a row (its `place`, Place.js). `model`: labels, or
// { label, icon, enabled } (enabled false: greyed, takes no click and no step). A click emits
// `picked(index)`; the view sets `current`. Left and Right pick the neighbour while focused. `stretch`: segments equal over the width. `tabs`: a panel's views across its header.
// `fits`: false with more than four values or wider than the width given.
// TODO: draw a Chip with a Menu in place of the track when !fits; the track shows (and may be cut) until then.
T.Control {
    id: root

    property var model: []
    property int current: 0
    property bool stretch: tabs
    property bool tabs: false
    readonly property string place: Place.of(root)
    readonly property int maxSegments: 4
    readonly property bool fits: model.length <= maxSegments && (width <= 0 || implicitWidth <= width)

    signal picked(index: int)

    function usable(index: int): bool {
        const m = model[index];
        return typeof m === "string" || m.enabled !== false;
    }

    // Over greyed segments; `wraps`: past an end to the other
    function stepBy(steps: int, wraps = false): void {
        const n = model.length;
        let i = current;
        for (let k = 0; k < Math.abs(steps); k++) {
            let j = i;
            do {
                j = wraps ? (j + Math.sign(steps) + n) % n : j + Math.sign(steps);
            } while (j >= 0 && j < n && j !== i && !usable(j))
            if (j < 0 || j >= n || j === i)
                break;
            i = j;
        }
        if (i !== current)
            picked(i);
    }

    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    padding: Theme.segmentInset
    implicitWidth: segments.implicitWidth + 2 * Theme.segmentInset
    implicitHeight: place === "row" ? Theme.controlHeight : Theme.formHeight
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.role: tabs ? Accessible.PageTabList : Accessible.Grouping

    Keys.onLeftPressed: root.stepBy(-1)
    Keys.onRightPressed: root.stepBy(1)

    T.ButtonGroup {
        id: group

        onClicked: button => root.picked((button as Segment).index)
    }

    background: Rectangle {
        radius: Theme.segmentTrackRadius
        color: Theme.fillSubtle
        border.width: 1
        border.color: Theme.fillSubtle

        FocusRing {
            id: ring

            control: root
            cornerRadius: parent.radius
        }
    }

    contentItem: RowLayout {
        id: segments

        spacing: Theme.segmentInset

        Repeater {
            model: root.model

            Segment {}
        }
    }

    component Segment: T.Button {
        id: segment

        required property var modelData
        required property int index

        readonly property string label: typeof modelData === "string" ? modelData : modelData.label
        readonly property string glyph: typeof modelData === "string" ? "" : modelData.icon ?? ""

        T.ButtonGroup.group: group
        checkable: false
        checked: index === root.current
        enabled: root.usable(index)
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        padding: 0
        Layout.fillWidth: root.stretch
        Layout.preferredWidth: root.stretch ? 1 : implicitWidth
        implicitWidth: content.implicitWidth + 2 * Theme.segmentPadding
        Layout.fillHeight: true
        implicitHeight: root.implicitHeight - 2 * Theme.segmentInset

        Accessible.role: root.tabs ? Accessible.PageTab : Accessible.RadioButton
        Accessible.name: label
        Accessible.selected: checked

        onPressed: ring.pointerUsed()

        background: Rectangle {
            radius: Theme.segmentRadius
            color: segment.checked ? Theme.selection : "transparent"

            HoverFill {
                radius: parent.radius
                pressed: segment.pressed
                shown: (segment.hovered || segment.pressed) && !segment.checked
            }
        }

        contentItem: Item {
            opacity: segment.enabled ? 1 : Theme.disabledOpacity

            Row {
                id: content

                anchors.centerIn: parent
                spacing: Theme.lineGap

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: segment.glyph !== ""
                    width: Theme.iconSmall
                    height: Theme.iconSmall
                    name: segment.glyph !== "" ? segment.glyph : "x"
                    color: segment.checked ? Theme.accentInk : Theme.inkDim
                }

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: segment.label
                    elide: Text.ElideNone
                    role: "control"
                    color: segment.checked ? Theme.ink : Theme.inkDim
                }
            }
        }
    }
}

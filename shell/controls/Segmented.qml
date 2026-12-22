pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import qs.theme
import qs.widgets

// One of two to four values or views: a track with the chosen segment raised in the selection fill.
// `model`: labels, or { label, icon }. A click emits `picked(index)`; the view sets `current`. Left and
// Right pick the neighbour while it has the keyboard focus. `size`: "row" or "form" height. `stretch`:
// fills the width, segments equal. `tabs`: a panel's views across its header (stretched, centred).
// `fits`: false with more than four values or wider than the width given.
// TODO: draw a Chip naming the current one with a Menu in place of the track when !fits; the track shows
// (and may be cut) until then.
T.Control {
    id: root

    property var model: []
    property int current: 0
    property bool stretch: tabs
    property bool tabs: false
    property string size: "row"
    readonly property int maxSegments: 4
    readonly property bool fits: model.length <= maxSegments && (width <= 0 || implicitWidth <= width)

    signal picked(index: int)

    // `steps` segments on from `current`, within the ends
    function stepBy(steps: int): void {
        const i = Math.max(0, Math.min(model.length - 1, current + steps));
        if (i !== current)
            picked(i);
    }

    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    padding: Theme.segmentInset
    implicitWidth: segments.implicitWidth + 2 * Theme.segmentInset
    implicitHeight: size === "form" ? Theme.formHeight : Theme.controlHeight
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
        border.color: Theme.fillBorder

        FocusRing {
            id: ring

            control: root
            cornerRadius: parent.radius
        }
    }

    contentItem: RowLayout {
        id: segments

        spacing: Theme.gapTight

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
            Row {
                id: content

                anchors.centerIn: parent
                spacing: Theme.gap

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
                    color: segment.checked ? Theme.ink : Theme.inkDim
                    font.pixelSize: Theme.smallFontSize
                }
            }
        }
    }
}

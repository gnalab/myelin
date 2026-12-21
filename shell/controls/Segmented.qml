pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// One of a fixed set of two to four values or views: a track with the
// chosen segment raised in the selection fill. `model`: labels, or
// { label, icon } (an Icons path). A click on a segment emits
// `picked(index)`; the view sets `current`. The Left and Right keys pick the
// segment before or after it while it has the keyboard focus (a view gives
// it); the focus ring shows then, and hides again once the pointer picks one.
// `size`: the whole track Theme.controlHeight tall ("row") or
// Theme.formHeight ("form": on a form's line beside its boxed fields).
// `stretch`: fills the width given, every segment as wide as the others.
// `tabs`: the views of a panel across its header (stretched, each segment's
// content centred in it). `fits`: false with more than four values or wider
// than the width given; such a choice is a Chip naming the current one and
// opening a Menu (design "General rules", Look C).
// TODO(A12): draw that Chip and Menu in place of the track when !fits, once
// patterns/Menu exists; until then the track shows (and may be cut).
Rectangle {
    id: root

    virtual readonly property string piece: "Segmented"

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

    implicitWidth: segments.implicitWidth + 2 * Theme.segmentInset
    implicitHeight: size === "form" ? Theme.formHeight : Theme.controlHeight
    radius: Theme.segmentTrackRadius
    color: Theme.fillSubtle
    border.width: 1
    border.color: Theme.fillBorder
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.role: tabs ? Accessible.PageTabList : Accessible.Grouping

    Keys.onLeftPressed: {
        ring.keyUsed();
        stepBy(-1);
    }
    Keys.onRightPressed: {
        ring.keyUsed();
        stepBy(1);
    }

    FocusRing {
        id: ring

        cornerRadius: root.radius
    }

    RowLayout {
        id: segments

        anchors.fill: parent
        anchors.margins: Theme.segmentInset
        spacing: Theme.gapTight

        Repeater {
            model: root.model

            Rectangle {
                id: segment

                required property var modelData
                required property int index

                readonly property string label: typeof modelData === "string" ? modelData : modelData.label
                readonly property string icon: typeof modelData === "string" ? "" : modelData.icon ?? ""
                readonly property bool chosen: index === root.current

                Layout.fillWidth: root.stretch
                Layout.preferredWidth: root.stretch ? 1 : implicitWidth
                implicitWidth: content.implicitWidth + 2 * Theme.segmentPadding
                Layout.fillHeight: true
                implicitHeight: root.implicitHeight - 2 * Theme.segmentInset
                radius: Theme.segmentRadius
                color: chosen ? Theme.selection : "transparent"

                Accessible.role: root.tabs ? Accessible.PageTab : Accessible.RadioButton
                Accessible.name: label
                Accessible.selected: chosen

                HoverFill {
                    radius: segment.radius
                    pressed: tap.pressed
                    shown: (hover.hovered || tap.pressed) && !segment.chosen
                }

                HoverHandler {
                    id: hover
                }

                TapHandler {
                    id: tap

                    gesturePolicy: TapHandler.WithinBounds
                    onTapped: {
                        ring.pointerUsed();
                        root.picked(segment.index);
                    }
                }

                Row {
                    id: content

                    anchors.centerIn: parent
                    spacing: Theme.gap

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: segment.icon !== ""
                        width: Theme.iconSmall
                        height: Theme.iconSmall
                        path: segment.icon !== "" ? segment.icon : Icons.x
                        color: segment.chosen ? Theme.accentInk : Theme.inkDim
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: segment.label
                        elide: Text.ElideNone
                        color: segment.chosen ? Theme.ink : Theme.inkDim
                        font.pixelSize: Theme.smallFontSize
                    }
                }
            }
        }
    }
}

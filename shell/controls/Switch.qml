pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.theme

// Turns a real thing on or off (a radio, the kill switch, visibility); never
// for navigation. Qt's switch with our track and knob: a click (or a drag of
// the knob, released on the switch) emits `clicked`; it never flips itself
// (not checkable): the view sets `checked` from the thing, so a refused
// change (rfkill) shows as it is. Dimmed while disabled (the hardware
// decides). A press takes no keyboard focus; the switch takes the press, so a
// row under it doesn't see the click as its own.
T.Switch {
    id: root

    property string name: ""

    checkable: false
    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    padding: 0
    implicitWidth: Theme.switchWidth
    implicitHeight: Theme.switchHeight
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.name: name

    indicator: Rectangle {
        width: root.width
        height: root.height
        radius: height / 2
        color: root.checked ? Theme.accent : Theme.divider

        Behavior on color {
            ColorAnimation {
                duration: Theme.quickDuration
            }
        }

        Rectangle {
            // As far from the ends as from the top and bottom
            readonly property int inset: Math.floor((parent.height - height) / 2)

            width: Theme.switchKnob
            height: Theme.switchKnob
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: root.checked ? parent.width - width - inset : inset
            color: Theme.knob

            Behavior on x {
                NumberAnimation {
                    duration: Theme.quickDuration
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.theme
import qs.ui.widgets

// Play or pause: an accent disc of playButtonSize, `icon.name` centred on it in the same box whichever glyph
// it shows, so the glyph doesn't shift. `name` is its Accessible.name. A press takes no keyboard focus.
T.Button {
    id: root

    property string name: ""

    implicitWidth: Theme.playButtonSize
    implicitHeight: implicitWidth
    padding: 0
    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.name: name

    background: Rectangle {
        radius: width / 2
        color: Theme.accent

        HoverFill {
            radius: parent.radius
            color: root.pressed ? Theme.pressShade : Theme.hover
            shown: root.hovered || root.pressed
        }
    }

    contentItem: Item {
        Icon {
            anchors.centerIn: parent
            width: Theme.iconMedium
            height: Theme.iconMedium
            name: root.icon.name
            color: Theme.inkOnAccent
        }
    }
}

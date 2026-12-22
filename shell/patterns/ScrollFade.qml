pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// Fades `flick`'s cut edges into `ground`. Declare it inside the Flickable or ListView: it puts itself
// over the list. A plain gradient, since a shader draws nothing in the software renderer.
Item {
    id: root

    required property Flickable flick
    property color ground: Theme.sunken
    property real size: Theme.scrollFade

    parent: flick
    anchors.fill: parent
    z: 1

    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: root.size
        visible: root.flick.contentY > root.flick.originY + 0.5
        gradient: Gradient {
            GradientStop {
                position: 0
                color: root.ground
            }
            GradientStop {
                position: 1
                color: "transparent"
            }
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: root.size
        visible: root.flick.contentY + root.flick.height < root.flick.originY + root.flick.contentHeight - 0.5
        gradient: Gradient {
            GradientStop {
                position: 0
                color: "transparent"
            }
            GradientStop {
                position: 1
                color: root.ground
            }
        }
    }
}

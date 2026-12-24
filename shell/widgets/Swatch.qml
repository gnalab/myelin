pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// A colour sample with a 1 px line around it, so a colour close to the surface still shows. `selectable`: one of
// a choice of colours, a click emits `picked`; it keeps the room of the ring that marks it `selected` (the
// colour in use), so a line of swatches holds still.
Item {
    id: root

    property color color: "transparent"
    property bool selectable: false
    property bool selected: false

    signal picked

    implicitWidth: Theme.swatchSize + (selectable ? 2 * Theme.selectedBorder : 0)
    implicitHeight: implicitWidth

    Rectangle {
        objectName: "ring"
        anchors.fill: parent
        visible: root.selected
        radius: Theme.swatchRadius + Theme.selectedBorder
        color: "transparent"
        border.width: Theme.selectedBorder
        border.color: Theme.ink
    }

    Rectangle {
        anchors.centerIn: parent
        width: Theme.swatchSize
        height: Theme.swatchSize
        radius: Theme.swatchRadius
        color: root.color
        border.width: 1
        border.color: Theme.divider
    }

    TapHandler {
        enabled: root.selectable
        onTapped: root.picked()
    }
}

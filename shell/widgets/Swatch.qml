pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// A colour sample with a 1 px line around it, so a colour close to the surface still shows.
Rectangle {

    implicitWidth: Theme.swatchSize
    implicitHeight: Theme.swatchSize
    radius: Theme.swatchRadius
    border.width: 1
    border.color: Theme.divider
}

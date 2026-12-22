pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// A colour sample (a copied colour): a small rounded square in `color`, with
// a 1 px line around it so a colour close to the surface's still shows.
Rectangle {
    readonly property string piece: "Swatch"

    implicitWidth: Theme.swatchSize
    implicitHeight: Theme.swatchSize
    radius: Theme.swatchRadius
    border.width: 1
    border.color: Theme.divider
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.impl

import qs.lib
import qs.theme

// A line icon: Lucide's SVG file shell/icons/<name>.svg (a 24x24 grid,
// stroked 2 wide), drawn at the item's size (Theme.iconSize unless set) and
// tinted in color. The stroke scales with it: 2 on the grid is 1.33 px at
// 16. The box stays the same whatever the icon, so swapping icons
// (play/pause) never moves a layout.
//
// ColorImage (the image Qt's own control icons use) renders the SVG for the
// screen's pixel ratio, then fills what it drew with the colour: a
// translucent colour blends once, also where strokes overlap. A name with no
// file draws nothing and warns once.
Item {
    id: root

    readonly property string piece: "Icon"

    // A Lucide name, e.g. "wifi-off" (lucide.dev/icons); "" for none
    required property string name
    property color color: Theme.inkDim

    implicitWidth: Theme.iconSize
    implicitHeight: Theme.iconSize

    ColorImage {
        anchors.fill: parent
        // A colour with no alpha would draw the file's own black
        visible: root.name !== "" && root.color.a > 0
        // In logical pixels: Qt renders an SVG at sourceSize times the
        // screen's pixel ratio
        sourceSize.width: root.width
        sourceSize.height: root.height
        source: root.name === "" ? "" : Qt.resolvedUrl(`../icons/${root.name}.svg`)
        color: root.color

        onStatusChanged: if (status === Image.Error)
            Log.warnOnce("island", `icon ${root.name}`, `no icon "${root.name}" in shell/icons/`)
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.impl

import qs.lib
import qs.theme

// A Lucide icon (shell/icons/<name>.svg, 24 grid, stroke 2) at the item's size, tinted in `color`; the
// stroke scales with it. ColorImage renders the SVG at the screen's pixel ratio, then fills it with the
// colour, so a translucent colour blends once where strokes overlap. A name with no file draws nothing
// and warns once.
Item {
    id: root

    // A Lucide name (lucide.dev/icons); "" for none
    required property string name
    property color color: Theme.inkDim

    implicitWidth: Theme.iconSize
    implicitHeight: Theme.iconSize

    ColorImage {
        anchors.fill: parent
        // A colour with no alpha would draw the file's own black
        visible: root.name !== "" && root.color.a > 0
        // Logical px: Qt renders an SVG at sourceSize times the screen's pixel ratio
        sourceSize.width: root.width
        sourceSize.height: root.height
        source: root.name === "" ? "" : Qt.resolvedUrl(`../icons/${root.name}.svg`)
        color: root.color

        onStatusChanged: if (status === Image.Error)
            Log.warnOnce("island", `icon ${root.name}`, `no icon "${root.name}" in shell/icons/`)
    }
}

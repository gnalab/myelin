pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Widgets

import qs.theme

// A tray icon, Theme.trayIconSize: an app's image (`source`), drawn in `tint` while `tinted` (never under the
// software renderer: it draws no shaders and the effect would leave the icon blank), or a glyph (`glyph`),
// always in `tint`. While `attention` an accent dot under it.
Item {
    id: root

    property string source: ""
    property string glyph: ""
    property color tint: Theme.ink
    property bool tinted: false
    property bool attention: false

    readonly property bool shaded: tinted && source !== "" && GraphicsInfo.api !== GraphicsInfo.Software

    implicitWidth: Theme.trayIconSize
    implicitHeight: Theme.trayIconSize

    IconImage {
        id: image

        anchors.fill: parent
        source: root.source
        asynchronous: true
        // While tinted only the effect's source
        visible: root.source !== "" && !root.shaded
    }

    // Colorization alone: MultiEffect applies saturation after it, so saturation -1 would turn every tint
    // grey. A sibling of the hidden image, not a layer.effect.
    MultiEffect {
        anchors.fill: image
        source: image
        visible: root.shaded
        saturation: 0
        colorization: 1
        colorizationColor: root.tint
    }

    Icon {
        anchors.fill: parent
        visible: root.glyph !== ""
        name: root.glyph
        color: root.tint
    }

    AttentionDot {
        under: root
        visible: root.attention
    }
}

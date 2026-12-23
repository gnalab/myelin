pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

import qs.services
import qs.theme

// The island's outline: the header (rest notch, peek or bar) with the dock as a lip under the bar, an open
// panel's sunken frame rising into a tab around its dock icon, the bar/dock line, one shadow with a thin
// dark outline. The paths are a pure function of the properties below; IslandBody animates them. Hanging
// (headerY 0) the header has a square top and concave fillets; floating, all corners round. The lip is
// clamped to the header, so the outline never crosses itself while the header narrows. The edge sits at
// y = pad. The shadow is a sibling of the outline, never a layer.effect (the software renderer draws none).
Item {
    id: root

    // The header's box: size, distance from the top edge, corner radius
    property real headerW: 0
    property real headerH: 0
    property real headerY: 0
    property real cornerR: 0
    // 0 when floating
    property real filletR: 0
    // The width the lip wants (dock or panel) and its depth (dock, frame, the frame's inset)
    property real lipW: 0
    property real lipDepth: 0
    // The open panel's frame (0: none) and its tab: centre from the island's centre line, rise (0: no tab)
    property real frameH: 0
    property real tabX: 0
    property real tabRise: 0

    readonly property int pad: paths.pad
    // As drawn (never out of the header)
    readonly property real lipWidth: geometry.lipW

    width: headerW + 2 * filletR + 2 * pad
    height: pad + headerY + headerH + lipDepth + pad

    readonly property var geometry: paths.shape(headerW, headerH, headerY, cornerR, filletR, lipW, lipDepth, frameH, tabX, tabRise)

    // Also the idle dim's hole
    IslandOutline {
        id: paths
    }

    // A blurred black copy of the outline, offset down. The source is hidden itself, so the outline shows once.
    ShaderEffectSource {
        id: shadowSource

        anchors.fill: outline
        sourceItem: outline
        visible: false
        live: Settings.values.island.shadow
    }

    MultiEffect {
        x: outline.x
        y: outline.y + Theme.shadowOffset
        width: outline.width
        height: outline.height
        visible: Settings.values.island.shadow
        source: shadowSource
        blurEnabled: true
        blurMax: Theme.shadowBlur
        blur: 1
        brightness: -1
        opacity: Theme.shadow.a
    }

    // Theme.shadowOutline: the path stroked 3 px wide under the shape, so 1 px shows outside its 1 px border
    Shape {
        anchors.fill: outline
        visible: Settings.values.island.shadow
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.shadowOutline
            strokeWidth: 3

            PathSvg {
                path: root.geometry.outline
            }
        }
    }

    // No children: the shadow's source is exactly the outline. Synchronous processing keeps the path in step
    // with the morph.
    Shape {
        id: outline

        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: Theme.surface
            strokeColor: Theme.border
            strokeWidth: 1

            PathSvg {
                path: root.geometry.outline
            }
        }

        ShapePath {
            fillColor: Theme.sunken
            strokeWidth: -1

            PathSvg {
                path: root.geometry.frame
            }
        }
    }

    // Inset Theme.separatorInset from the lip's sides, faded at both ends
    Item {
        x: root.geometry.lipL + Theme.separatorInset
        y: root.geometry.barBottom - (Theme.separator === "groove" ? 1 : 0)
        width: Math.max(0, root.geometry.lipW - 2 * Theme.separatorInset)
        height: Theme.separator === "groove" ? 2 : 1
        visible: width > 0 && root.lipDepth > 0
        opacity: Math.min(1, root.lipDepth / Theme.lipShoulderHeight)

        Repeater {
            model: Theme.separator === "groove" ? [Theme.grooveDark, Theme.grooveLight] : [Theme.separatorHairline]

            Rectangle {
                id: line

                required property color modelData
                required property int index

                y: index
                width: parent.width
                height: 1

                gradient: Gradient {
                    orientation: Gradient.Horizontal

                    GradientStop {
                        position: 0
                        color: Qt.alpha(line.modelData, 0)
                    }
                    GradientStop {
                        position: 0.14
                        color: line.modelData
                    }
                    GradientStop {
                        position: 0.86
                        color: line.modelData
                    }
                    GradientStop {
                        position: 1
                        color: Qt.alpha(line.modelData, 0)
                    }
                }
            }
        }
    }
}

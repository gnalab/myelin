pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

import qs.island

// The idle dim's shade: black over the item but `hole` (the island while the countdown peeks; empty: none).
// The hole is the island's own outline (IslandOutline), so the dim reaches into a rounded peek's corners;
// without an island body, the hit rectangle. One shape with the hole cut out, so the item's opacity is the
// shade's. A surface mask only stops input: the hole has to be painted.
Item {
    id: root

    property rect hole: Qt.rect(0, 0, 0, 0)

    readonly property bool cut: hole.width > 0 && hole.height > 0
    readonly property var body: IslandState.body
    readonly property real filletR: body ? body.filletR : 0
    // An IslandShape item's top left: the fillets and a pad beside the hole, the pad above the edge
    readonly property point origin: Qt.point(hole.x - filletR - outline.pad, -outline.pad)
    // In those coordinates
    readonly property string holePath: {
        if (!cut)
            return "";
        if (!body) {
            const x = filletR + outline.pad;
            const y = outline.pad;
            return `M ${x} ${y} h ${hole.width} v ${hole.height} h ${-hole.width} Z`;
        }
        return outline.shape(hole.width, hole.height - body.y, body.y, body.cornerRadius, filletR, 0, 0, 0, 0, 0).outline;
    }

    IslandOutline {
        id: outline
    }

    // Black in either style, not a theme colour
    Rectangle {
        anchors.fill: parent
        visible: !root.cut
        color: "black"
    }

    // The even-odd fill leaves the hole out
    Shape {
        objectName: "dimHole"
        x: root.origin.x
        y: root.origin.y
        visible: root.cut
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "black"
            fillRule: ShapePath.OddEvenFill
            strokeWidth: -1

            PathSvg {
                path: `M ${-root.origin.x} ${-root.origin.y} h ${root.width} v ${root.height} h ${-root.width} Z ` + root.holePath
            }
        }
    }
}

import QtQuick
import QtQuick.Shapes

import qs.island
import qs.theme

// The idle dim's shade: black over the whole item but `hole` (the island's
// hit area while the countdown peeks, so the peek stays readable; empty:
// none). The hole is the island's own outline (IslandShape.Outline, from
// IslandState.body's header: a peek has no lip), so the dim reaches into
// the corners of a rounded peek and around its fillets at the top edge;
// without an island body, the hit area's rectangle. One shape with the
// outline cut out, so the item's opacity is the shade's. A surface mask
// only stops input; the hole has to be painted.
Item {
    id: root

    property rect hole: Qt.rect(0, 0, 0, 0)

    readonly property bool cut: hole.width > 0 && hole.height > 0
    // The island's header (IslandBody), for its outline
    readonly property var body: IslandState.body
    // The fillets as IslandBody gives them to its IslandShape: full hanging
    // from the edge, none floating
    readonly property real filletR: body ? Theme.edgeFillet * Math.max(0, 1 - body.y / Theme.floatGap) : 0
    // Where the outline's coordinates start (an IslandShape item's top
    // left: the fillets and a pad beside the hole, the pad above the edge)
    readonly property point origin: Qt.point(hole.x - filletR - outline.pad, -outline.pad)
    // The hole, in those coordinates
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

    IslandShape.Outline {
        id: outline
    }

    // An overlay that darkens the screen, not a theme colour: black in
    // every palette
    Rectangle {
        anchors.fill: parent
        visible: !root.cut
        color: "black"
    }

    // The whole item, then the hole: the even-odd fill leaves the hole out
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

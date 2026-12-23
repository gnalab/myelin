pragma ComponentBehavior: Bound

import QtQuick

import qs.modulelist
import qs.island
import qs.island.bar
import qs.lib
import qs.registry
import qs.services
import qs.theme
import qs.widgets

// The bar: three zones of parts (bar.left, bar.center, bar.right) over the synth; the dock hangs under it.
// The centre is also the caption slot: a hovered item names itself there. The bar stays within
// Theme.barMaxWidth by folding one part (the tray): its zone gives it the room left (Zone.foldRoom), it
// draws what fits and the rest behind a +n chip; then the centre draws only what the sides leave (the clock
// elides). Other parts too wide still widen the bar. Only the parts take clicks.
IslandView {
    id: root

    required property string output

    // The core's, else a module's (null while its module is off: its slot takes no room)
    readonly property var parts: Object.assign({}, moduleParts.parts, {
        workspaces: workspacesPart,
        clock: clockPart,
        layout: layoutPart,
        battery: batteryPart
    })

    PartViews {
        id: moduleParts
    }

    // The first zone naming the folding part ("" without one)
    readonly property string foldZone: BarParts.folding === "" ? "" : Settings.values.bar.left.includes(BarParts.folding) ? "left" : Settings.values.bar.center.includes(BarParts.folding) ? "center" : Settings.values.bar.right.includes(BarParts.folding) ? "right" : ""
    readonly property int foldIndex: foldZone === "" ? -1 : Settings.values.bar[foldZone].indexOf(BarParts.folding)

    Binding {
        target: IslandState
        property: "barFoldCount"
        value: root.foldZone === "left" ? leftZone.foldCount : root.foldZone === "center" ? centerZone.foldCount : root.foldZone === "right" ? rightZone.foldCount : 0
    }

    // Up: the previous workspace, down: the next
    function scrolled(event: WheelEvent): void {
        const step = workspaceNotches.step(event);
        if (step !== 0)
            Compositor.stepWorkspace(output, step);
    }

    WheelSteps {
        id: workspaceNotches

        interval: Theme.workspaceScrollGap
    }

    // Both sides are as wide, so the centre stays centred
    readonly property real sideWidth: Math.max(leftZone.implicitWidth, rightZone.implicitWidth)
    // The bar's limit less both sides, their padding and the gaps around the centre
    readonly property real centreRoom: Theme.barMaxWidth - 2 * (sideWidth + Theme.barPadding + Theme.barGroupGap)
    readonly property real centreWidth: Math.min(centerZone.implicitWidth, Math.max(0, centreRoom))

    implicitWidth: Math.max(Theme.barMinWidth, Math.max(Theme.clockWidth, centreWidth + 2 * Theme.barGroupGap) + 2 * (sideWidth + Theme.barPadding))
    implicitHeight: Theme.barHeight
    radius: Theme.barRadius

    readonly property bool captioned: Caption.active

    Synth {
        // Masked to the free space between the side zones and the centre (or the caption) at drawn widths
        anchors.fill: parent
        leftEnd: leftZone.x + leftZone.width
        rightStart: rightZone.x
        centreHalf: (root.captioned ? Caption.contentWidth : root.centreWidth) / 2
        // Off (also with the bar closed, island.motion not "full", the media module off): cava doesn't run
        running: root.active && Settings.values.bar.synth && Theme.motion === "full" && Settings.moduleOn("media")
    }

    // Under a caption it fades out but keeps its width, so the bar never resizes on hover
    Zone {
        id: centerZone

        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Theme.barGroupGap
        names: Settings.values.bar.center
        parts: root.parts
        foldAt: root.foldZone === "center" ? root.foldIndex : -1
        budget: root.foldZone === "center" ? root.centreRoom : 0
        room: root.centreRoom
        opacity: root.captioned ? 0 : 1
        onScrolled: event => root.scrolled(event)

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.captionFade
                easing.type: Easing.Linear
            }
        }
    }

    Zone {
        id: leftZone

        anchors.left: parent.left
        anchors.leftMargin: Theme.barPadding
        spacing: Theme.barLeftSpacing
        names: Settings.values.bar.left
        parts: root.parts
        foldAt: root.foldZone === "left" ? root.foldIndex : -1
        budget: root.foldZone === "left" ? root.sideBudget : 0
        onScrolled: event => root.scrolled(event)
    }

    Zone {
        id: rightZone

        anchors.right: parent.right
        anchors.rightMargin: Theme.barPadding
        spacing: Theme.barRightSpacing
        names: Settings.values.bar.right
        parts: root.parts
        foldAt: root.foldZone === "right" ? root.foldIndex : -1
        budget: root.foldZone === "right" ? root.sideBudget : 0
        onScrolled: event => root.scrolled(event)
    }

    // Both sides as wide as the wider, around the centre's natural width (clock not elided) and its gaps,
    // at least clockWidth
    readonly property real sideBudget: (Theme.barMaxWidth - Math.max(Theme.clockWidth, centerZone.naturalWidth + 2 * Theme.barGroupGap)) / 2 - Theme.barPadding

    BarCaption {
        anchors.centerIn: parent
        height: parent.height
        room: Math.max(0, root.width - 2 * (root.sideWidth + Theme.barPadding + Theme.barGroupGap))
        shown: root.captioned
    }

    Component {
        id: workspacesPart

        WorkspacesPart {
            output: root.output
        }
    }

    Component {
        id: clockPart

        ClockPart {}
    }

    Component {
        id: layoutPart

        LayoutPart {}
    }

    Component {
        id: batteryPart

        BatteryPart {}
    }
}

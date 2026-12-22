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

// Normal bar: three zones of parts (bar.left, bar.center, bar.right: the
// workspace dots, the clock, the keyboard layout, the battery;
// registry/BarParts.qml, one file each in island/bar/; and the modules'
// parts, modulelist/PartViews.qml, such as the tray) over the synth. The
// state icons live in the dock under it. The centre is also the caption slot
// (Caption, BarCaption): a hovered dot, clock, keyboard layout, battery, mic
// glyph, tray item, `+n` or dock icon names itself there in place of the
// centre zone, and so does a media title cut short (without full
// island.motion).
//
// The bar stays within Theme.barMaxWidth by folding the part that folds
// (BarParts.folding: the tray module's part): the first one of the left,
// centre and right zones gets the room its zone has left (Zone.foldRoom) and
// draws only what fits there, the rest behind a +n chip; how many it draws
// goes to IslandState.barFoldCount. Only that part folds: other parts too
// wide for the limit still widen the bar. The tray folds first (its room is
// counted from the centre's whole width); then the centre zone draws only
// what the sides leave it (centreRoom: the clock elides), so the gap between
// the zones (barGroupGap) never goes.
//
// Input: a workspace dot focuses its workspace, the wheel anywhere over the
// zone holding the dots steps to the previous or next one; the keyboard
// layout switches to the next one on a click, the next or previous one on
// the wheel; the battery opens Power; a module's part takes its own input
// (the tray's icons, its +n and the mic glyph). The rest of the bar takes
// no clicks.
IslandView {
    id: root

    required property string output

    // The parts by their names in the settings: the core's, else a
    // module's (null while its module is off: its slot takes no room)
    readonly property var parts: Object.assign({}, moduleParts.parts, {
        workspaces: workspacesPart,
        clock: clockPart,
        layout: layoutPart,
        battery: batteryPart
    })

    PartViews {
        id: moduleParts
    }

    // The zone holding the part that folds: the first of the left, centre
    // and right zones that names it ("" and -1 without one)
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

    // The wider side zone: both sides are as wide, so the centre stays
    // centred
    readonly property real sideWidth: Math.max(leftZone.implicitWidth, rightZone.implicitWidth)
    // The most the centre zone may draw: the bar's limit less both sides,
    // their padding and the gap on each side of the centre
    readonly property real centreRoom: Theme.barMaxWidth - 2 * (sideWidth + Theme.barPadding + Theme.barGroupGap)
    // The centre as drawn
    readonly property real centreWidth: Math.min(centerZone.implicitWidth, Math.max(0, centreRoom))

    implicitWidth: Math.max(Theme.barMinWidth, Math.max(Theme.clockWidth, centreWidth + 2 * Theme.barGroupGap) + 2 * (sideWidth + Theme.barPadding))
    implicitHeight: Theme.barHeight
    radius: Theme.barRadius

    // A caption shows in the centre (bar.caption)
    readonly property bool captioned: Caption.active

    // The bar's free space takes no clicks: only its parts do (see above)
    Synth {
        // Over the whole bar, masked to the free space between the side
        // zones and the centre: the caption while one shows, else the centre
        // zone, at their drawn widths
        anchors.fill: parent
        leftEnd: leftZone.x + leftZone.width
        rightStart: rightZone.x
        centreHalf: (root.captioned ? Caption.contentWidth : root.centreWidth) / 2
        // Off (bar.synth false, the bar closed, island.motion not "full",
        // the media module off: it draws what plays): nothing drawn, and
        // cava doesn't run
        running: root.active && Settings.values.bar.synth && Theme.motion === "full" && Settings.moduleOn("media")
    }

    // Centred on the bar, whatever sits left and right of it. Under a
    // caption it fades out but keeps its width, so the bar never resizes on
    // hover.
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

    // A side zone's room: both sides are as wide as the wider one, around
    // the centre's whole width (its natural width: the clock not elided)
    // and its gaps (at least clockWidth)
    readonly property real sideBudget: (Theme.barMaxWidth - Math.max(Theme.clockWidth, centerZone.naturalWidth + 2 * Theme.barGroupGap)) / 2 - Theme.barPadding

    // Centred in the room between the side zones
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

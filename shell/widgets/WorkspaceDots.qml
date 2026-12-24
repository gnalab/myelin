pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.services
import qs.theme

// One dot per workspace of Compositor.workspacesOn; the active one a wider pill. An urgent dot turns ink and
// pulses once (full motion only). Its look from its `place`: "rest" (the rest notch) and "side" (a side
// monitor's strip, its active pill muted, its `hovered` dot growing by half) are unscaled by design; "bar" is
// scaled and takes the pointer: a click focuses a dot's workspace, `pointed` is the dot nearest the pointer
// while it is within Theme.dotHitMargin of the dots.
Row {
    id: root

    required property string output
    required property string place
    // The index of the dot under the pointer (-1: none), set by the side strip
    property int hovered: -1

    readonly property bool interactive: place === "bar"
    readonly property int dotSize: place === "rest" ? Theme.restDotSize : place === "side" ? Theme.sideDotSize : Theme.barDotSize
    readonly property int activeWidth: place === "rest" ? Theme.restDotActiveWidth : place === "side" ? 3 * dotSize : Theme.barDotActiveWidth
    readonly property color activeColor: place === "side" ? Theme.sideDotActive : Theme.accent
    readonly property real hoverScale: place === "side" ? Theme.sideDotHoverScale : 1
    readonly property int pointed: pointer.hovered ? indexAt(pointer.point.position.x) : -1

    readonly property var workspaces: Compositor.workspacesOn(output)
    readonly property int count: workspaces.length

    spacing: place === "rest" ? Theme.restDotSpacing : place === "side" ? Theme.sideDotSpacing : Theme.barDotSpacing

    function indexAt(x: real): int {
        let best = -1;
        let dist = Infinity;
        for (let i = 0; i < dots.count; i++) {
            const dot = dots.itemAt(i);
            const d = dot ? Math.abs(dot.x + dot.width / 2 - x) : Infinity;
            if (d < dist) {
                best = i;
                dist = d;
            }
        }
        return best;
    }

    HoverHandler {
        id: pointer

        enabled: root.interactive
        margin: Theme.dotHitMargin
    }

    Repeater {
        id: dots

        // Keyed by id, so a workspace keeps its dot (and its running animations) while its state changes
        model: ScriptModel {
            values: root.workspaces
            objectProp: "id"
        }

        Rectangle {
            id: dot

            required property var modelData
            required property int index
            readonly property bool urgent: modelData.urgent

            onUrgentChanged: if (urgent && Theme.pulseDuration > 0)
                pulse.restart()

            anchors.verticalCenter: parent.verticalCenter
            width: dot.modelData.active ? root.activeWidth : root.dotSize
            height: root.dotSize
            radius: height / 2
            color: dot.modelData.active ? root.activeColor : dot.modelData.urgent ? Theme.ink : Theme.dotIdle

            Behavior on width {
                NumberAnimation {
                    duration: Theme.quickDuration
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on color {
                ColorAnimation {
                    duration: Theme.quickDuration
                }
            }

            // The hover growth, apart from `scale` (the urgent pulse)
            transform: Scale {
                origin.x: dot.width / 2
                origin.y: dot.height / 2
                xScale: grown.value
                yScale: grown.value
            }

            QtObject {
                id: grown

                property real value: dot.index === root.hovered && !dot.modelData.active ? root.hoverScale : 1

                Behavior on value {
                    NumberAnimation {
                        duration: Theme.quickDuration
                        easing.type: Easing.OutCubic
                    }
                }
            }

            // 1 -> 1.8 -> 1 over pulseDuration
            SequentialAnimation {
                id: pulse

                NumberAnimation {
                    target: dot
                    property: "scale"
                    to: 1.8
                    duration: Theme.pulseDuration / 2
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: dot
                    property: "scale"
                    to: 1
                    duration: Theme.pulseDuration / 2
                    easing.type: Easing.InOutCubic
                }
            }

            TapHandler {
                enabled: root.interactive
                margin: Theme.dotHitMargin
                onTapped: Compositor.focusWorkspace(dot.modelData.id)
            }
        }
    }
}

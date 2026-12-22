pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.theme
import qs.widgets

// A level from 0 to `to` (above 1 for a boost limit): a thin track filled in the accent (inkMuted while
// `muted`), with a mark at 1 when `tick` is set and `to` passes it. The view sets `level`. A drag or click
// anywhere on its height, the wheel and Left/Right (with the keyboard focus) move Qt's `value` and emit
// `moved`; the view reads `value` and sets `level`. A drag or click lands on a whole percent, a key moves
// by `step`, a wheel notch by `step` (a touchpad by its share; up raises it, natural scrolling too). After the view answers, `value` is `level`
// again, so a refused level stays shown as it is. A level above `to` fills the track. `animated`: a level
// set from outside glides (Track). `steps` (2 or more): that many stops from 0 to `to`, a tick at each,
// and every input lands on one. `length`: "main" or "list", the LevelRow form that lays the bar out.
T.Slider {
    id: root

    property real level: 0
    property real step: 0.05
    property bool tick: false
    property bool muted: false
    property bool animated: false
    property int steps: 0
    property string length: "main"
    readonly property bool stepped: steps > 1

    // Wheel angle not yet turned into steps (stepped: whole steps only)
    property real wheelRest: 0

    // `n` steps up (or down) by `step` (stepped: by a step), within the ends
    function stepBy(n: real): void {
        const was = value;
        value = Math.max(from, Math.min(to, value + n * (stepped ? stepSize : step)));
        if (value !== was)
            moved();
    }

    // `value` back to the view's level (not while held: the drag owns it)
    function sync(): void {
        if (!pressed)
            value = level;
    }

    from: 0
    to: 1
    // Qt rounds a press or a drag to stepSize (valueAt): whole percents
    stepSize: stepped ? to / (steps - 1) : 0.01
    snapMode: stepped ? T.Slider.SnapAlways : T.Slider.NoSnap
    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    padding: 0
    implicitWidth: Theme.sliderWidth
    implicitHeight: Theme.sliderHeight

    onLevelChanged: sync()
    onToChanged: sync()
    onPressedChanged: sync()
    // Later, so the view's own handler sets the level first
    onMoved: Qt.callLater(root.sync)
    Component.onCompleted: sync()

    // A pointer press or the wheel hides the focus ring (passive: both stay the slider's)
    PointHandler {
        onActiveChanged: if (active)
            ring.pointerUsed()
    }

    Keys.onLeftPressed: root.stepBy(-1)
    Keys.onRightPressed: root.stepBy(1)

    // A wheel event: notches up raise it; with natural scrolling (`inverted`) the deltas come turned
    // around, so they are turned back, as Qt's Slider does
    function wheel(event: var): void {
        ring.pointerUsed();
        const notches = event.angleDelta.y / 120 * (event.inverted ? -1 : 1);
        if (!stepped) {
            stepBy(notches);
            return;
        }
        wheelRest += notches;
        const n = wheelRest > 0 ? Math.floor(wheelRest) : Math.ceil(wheelRest);
        wheelRest -= n;
        stepBy(n);
    }

    // Anywhere on the slider (Qt's own wheel steps by stepSize, a percent)
    WheelHandler {
        onWheel: event => root.wheel(event)
    }

    handle: null

    background: Item {
        Track {
            id: track

            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            value: root.level / root.to
            fillColor: root.muted ? Theme.inkMuted : Theme.accent
            animated: root.animated

            FocusRing {
                id: ring

                control: root
                cornerRadius: track.radius
            }
        }

        // A tick at each step, the ends' inside the track
        Repeater {
            model: root.stepped ? root.steps : 0

            Rectangle {
                required property int index

                x: Math.round(index / (root.steps - 1) * (track.width - width))
                anchors.verticalCenter: track.verticalCenter
                width: Theme.sliderTickWidth
                height: Theme.sliderTickHeight
                radius: width / 2
                color: Theme.ink
            }
        }

        // 100 % on a track that goes past it
        Rectangle {
            visible: root.tick && root.to > 1 && !root.stepped
            x: Math.round(track.width / root.to - width / 2)
            anchors.verticalCenter: track.verticalCenter
            width: Theme.sliderTickWidth
            height: Theme.sliderTickHeight
            color: Theme.inkDim
        }
    }
}

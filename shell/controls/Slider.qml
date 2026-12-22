pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.theme
import qs.widgets

// A level from 0 to `to` (1 unless the level can go past 100 %, e.g. a
// volume boost; a boost row's `to` is its limit): Qt's slider as a thin
// track, filled in the accent (inkMuted while `muted`), with a mark at 1
// when `tick` is set and `to` passes it. The view sets `level` and the
// track shows it. A drag anywhere on the slider's height, a click (on its
// release: Qt's), the wheel anywhere on it and the Left and Right keys
// (while it has the keyboard focus: a view gives it, e.g. on Up and Down)
// move Qt's `value` and emit `moved`: the view reads `value` and sets
// `level`. A drag or a click lands on a whole percent, a key moves by
// `step`, the wheel by `step` a notch (a touchpad by its share of one).
// Once the view has answered, `value` is `level` again (a level the view
// refused stays shown as it is). A level above `to` (boosted by another
// mixer) fills the track. The focus ring shows with the keyboard focus, and
// hides again once the pointer moves the slider. `animated`: a level set
// from outside moves the fill over a moment (Track). `steps` (2 or more): a
// level with that many steps from 0 to `to` (a keyboard light's Off, Low,
// High: 3), a tick at each; a drag, a click, the wheel and the keys land on
// one. `length`: the form of the level row it sits in, "main" (its bar after
// the icon, to the value) or "list" (after the name's share,
// Theme.levelTitleShare): the row lays the bar out (LevelRow), so each
// form's bars are one length (design "General rules" G).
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
    // (later: the view's own handler sets the level first)
    onMoved: Qt.callLater(root.sync)
    Component.onCompleted: sync()

    // A pointer press or the wheel hides the focus ring (passive: the press
    // and the wheel stay the slider's)
    PointHandler {
        onActiveChanged: if (active)
            ring.pointerUsed()
    }

    Keys.onLeftPressed: root.stepBy(-1)
    Keys.onRightPressed: root.stepBy(1)

    // Anywhere on the slider (Qt's own wheel steps by stepSize, a percent)
    WheelHandler {
        onWheel: event => {
            ring.pointerUsed();
            const notches = event.angleDelta.y / 120;
            if (!root.stepped) {
                root.stepBy(notches);
                return;
            }
            root.wheelRest += notches;
            const n = root.wheelRest > 0 ? Math.floor(root.wheelRest) : Math.ceil(root.wheelRest);
            root.wheelRest -= n;
            root.stepBy(n);
        }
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

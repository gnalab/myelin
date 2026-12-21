pragma ComponentBehavior: Bound

import QtQuick

import qs.lib
import qs.theme
import qs.widgets

// A level from 0 to `to` (1 unless the level can go past 100 %, e.g. a
// volume boost): a thin track, filled in the accent (inkMuted while `muted`),
// with a mark at 1 when `tick` is set and `to` passes it. The whole height is
// the drag target: a press or a drag anywhere on it emits `moved(value)` in
// whole percents (0.01). The wheel and the Left and Right keys move it by
// `step` (to a multiple of it); the wheel only while the pointer is on the
// track (Theme.hitMargin around it): elsewhere it goes on to a list that
// scrolls. A value above `to` (boosted by another mixer) fills the track;
// the wheel and the keys don't push it further up. The keys work while the
// slider has the keyboard focus (a view gives it, e.g. on Up and Down); the
// focus ring shows then, and hides again once the pointer moves the slider.
// `animated`: a value set from outside moves the fill over a moment (Track).
// `steps` (2 or more): a level with that many steps from 0 to `to` (a
// keyboard light's Off, Low, High: 3), a tick at each; a press or a drag
// lands on the nearest one, the wheel and the keys move one step at a time.
// `length`: the form of the level row it sits in, "main" (its bar after the
// icon, to the value) or "list" (after the name's share,
// Theme.levelTitleShare): the row lays the bar out (LevelRow), so each
// form's bars are one length (design "General rules" G).
Item {
    id: root

    readonly property string piece: "Slider"

    property real value: 0
    property real to: 1
    property bool tick: false
    property real step: 0.05
    property bool muted: false
    property bool animated: false
    property int steps: 0
    property string length: "main"
    readonly property bool stepped: steps > 1
    // The step `value` is nearest to (stepped)
    readonly property int stepIndex: stepped ? Math.round(Math.max(0, Math.min(1, value / to)) * (steps - 1)) : -1

    // Wheel angle not yet turned into steps (touchpads send small ones)
    property real wheelRest: 0

    signal moved(value: real)

    // The level of step `i` (stepped)
    function stepLevel(i: int): real {
        return i / (steps - 1) * to;
    }

    function moveTo(x: real): void {
        ring.pointerUsed();
        const f = Math.max(0, Math.min(1, x / width));
        if (stepped) {
            const i = Math.round(f * (steps - 1));
            if (i !== stepIndex)
                moved(stepLevel(i));
            return;
        }
        moved(Steps.snapped(f * to, to));
    }

    // `n` times `step` up (or down), as Steps.by moves a level; stepped:
    // `n` steps, within the ends
    function stepBy(n: int): void {
        if (stepped) {
            const i = Math.max(0, Math.min(steps - 1, stepIndex + n));
            if (i !== stepIndex)
                moved(stepLevel(i));
            return;
        }
        const v = Steps.by(value, n, step, to);
        if (v >= 0)
            moved(v);
    }

    function wheel(event: var): void {
        const nearTrack = Math.abs(event.y - height / 2) <= track.height / 2 + Theme.hitMargin;
        if (!nearTrack) {
            event.accepted = false;
            return;
        }
        wheelRest += event.angleDelta.y;
        const n = wheelRest > 0 ? Math.floor(wheelRest / 120) : Math.ceil(wheelRest / 120);
        wheelRest -= n * 120;
        ring.pointerUsed();
        stepBy(n);
    }

    implicitWidth: Theme.sliderWidth
    implicitHeight: Theme.sliderHeight

    Accessible.role: Accessible.Slider

    Keys.onLeftPressed: {
        ring.keyUsed();
        stepBy(-1);
    }
    Keys.onRightPressed: {
        ring.keyUsed();
        stepBy(1);
    }

    Track {
        id: track

        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        value: root.value / root.to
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

    // A press grabs the pointer, so nothing under the slider sees it
    MouseArea {
        anchors.fill: parent
        preventStealing: true
        onPressed: mouse => root.moveTo(mouse.x)
        onPositionChanged: mouse => root.moveTo(mouse.x)
        onWheel: wheel => root.wheel(wheel)
    }
}

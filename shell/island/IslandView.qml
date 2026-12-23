pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// Base for the island's states: a view sets the island's size (implicitWidth/Height) and fades in when active
Item {
    id: root

    property bool active: false
    // Hanging from the top edge (rest notch, peeks) or floating below it
    property bool attached: false
    property real radius: implicitHeight / 2
    property bool wantsKeyboard: false
    // A window it opened has the keyboard (a file chooser): the island takes none, draws nothing, takes no
    // input and stays open as it is until this ends
    property bool lendsKeyboard: false

    opacity: 0
    visible: opacity > 0
    enabled: active

    // contentRise up, or on a panel switch contentSlide away from the new dock icon's side
    transform: Translate {
        id: shift
    }

    Component.onCompleted: opacity = active ? 1 : 0

    // The view going away fades out at once; the new one starts contentDelay later. A "swap" peek cross-fades
    // both at once, in place. Explicit animations, not a Behavior: a Behavior reads durations bound to
    // `active` before they update, so each side would get the other's timing.
    onActiveChanged: {
        crossFade = IslandState.motion === "swap";
        const sideways = IslandState.motion === "switch";
        const slide = sideways ? IslandState.motionDir * Theme.contentSlide : 0;
        const rise = sideways || crossFade ? 0 : -Theme.contentRise;
        if (active) {
            fadeOut.stop();
            // A view that was gone starts from its side; one still fading out turns around where it is
            if (opacity === 0) {
                shift.x = slide;
                shift.y = rise;
            }
            fadeIn.restart();
        } else {
            fadeIn.stop();
            outX.to = -slide;
            outY.to = rise;
            fadeOut.restart();
        }
    }

    // Set before the animations start, which read it
    property bool crossFade: false

    SequentialAnimation {
        id: fadeIn

        PauseAnimation {
            duration: root.crossFade ? 0 : Theme.contentDelay
        }
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "opacity"
                to: 1
                duration: root.crossFade ? Theme.crossFadeDuration : Theme.fadeInDuration
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: shift
                property: "x"
                to: 0
                duration: Theme.contentMove
                easing.type: Theme.morphEasing
            }
            NumberAnimation {
                target: shift
                property: "y"
                to: 0
                duration: Theme.contentMove
                easing.type: Theme.morphEasing
            }
        }
    }

    ParallelAnimation {
        id: fadeOut

        NumberAnimation {
            target: root
            property: "opacity"
            to: 0
            duration: root.crossFade ? Theme.crossFadeDuration : Theme.fadeOutDuration
            easing.type: Easing.Linear
        }
        NumberAnimation {
            id: outX

            target: shift
            property: "x"
            duration: Theme.fadeOutDuration
            easing.type: Easing.Linear
        }
        NumberAnimation {
            id: outY

            target: shift
            property: "y"
            duration: Theme.fadeOutDuration
            easing.type: Easing.Linear
        }
    }
}

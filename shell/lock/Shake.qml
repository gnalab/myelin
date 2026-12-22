pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// A wrong password's shake, as the field's transform: run() moves it
// `distance` out, back past the middle, out and home, two shakes over
// lockShakeDuration.
Translate {
    id: root

    // How far either way, in px (Theme.lockShake in the lock's unit)
    property real distance: 0

    function run(): void {
        legs.restart();
    }

    readonly property SequentialAnimation legs: SequentialAnimation {
        NumberAnimation {
            target: root
            property: "x"
            to: root.distance
            duration: Theme.lockShakeDuration / 4
        }
        NumberAnimation {
            target: root
            property: "x"
            to: -root.distance
            duration: Theme.lockShakeDuration / 4
        }
        NumberAnimation {
            target: root
            property: "x"
            to: root.distance
            duration: Theme.lockShakeDuration / 4
        }
        NumberAnimation {
            target: root
            property: "x"
            to: 0
            duration: Theme.lockShakeDuration / 4
        }
    }
}

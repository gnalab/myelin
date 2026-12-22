pragma ComponentBehavior: Bound

import QtQuick

// Wheel events as steps: deltas add up to a notch (120; a touchpad sends many small ones) and a turn
// the other way starts over. step(): -1 for a notch up, 1 down, the way the wheel turns also under
// natural scrolling; 0 until a notch. After a step, deltas for `interval` ms are dropped (0: none).
// Imports only QtQuick, QtQml and Quickshell: every layer may use it.
Timer {
    // The deltas since the last step
    property real sum: 0

    function step(event: var): int {
        if (interval > 0 && running)
            return 0;
        const d = event.angleDelta.y * (event.inverted ? -1 : 1);
        if (d * sum < 0)
            sum = 0;
        sum += d;
        if (Math.abs(sum) < 120)
            return 0;
        const notch = sum > 0 ? -1 : 1;
        sum = 0;
        if (interval > 0)
            restart();
        return notch;
    }
}

pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

// The keyboard focus moving on Up and Down between a panel's row controls (sliders, steppers, a chip),
// top to bottom, as "stops".
// Imports only QtQuick, QtQml and Quickshell: every layer may use it.
Singleton {
    // The index of the stop with the keyboard focus, -1 for none; a stop may be null (a row not made yet)
    function focused(stops: var): int {
        return stops.findIndex(c => c !== null && c.activeFocus);
    }

    // The index `delta` stops on from `from` (-1: none, gives the first), kept within `count`
    function next(from: int, delta: int, count: int): int {
        return from < 0 ? 0 : Math.max(0, Math.min(count - 1, from + delta));
    }
}

pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

// A level (0 to `to`, above 1 for a boost) moved in whole percents, and a number moved by a fixed step.
// Imports only QtQuick, QtQml and Quickshell: every layer may use it.
Singleton {
    // `value` moved by `steps` times `step`, rounded to the step's decimals (no 0.30000000000000004), within
    // min..max
    function stepped(value: real, steps: int, step: real, min: real, max: real): real {
        const s = String(step);
        const dot = s.indexOf(".");
        const v = Number((value + steps * step).toFixed(dot < 0 ? 0 : s.length - dot - 1));
        return Math.max(min, Math.min(max, v));
    }

    // The choice `steps` away from `current` in `all`, stopping at the ends
    function choice(all: var, current: var, steps: int): var {
        return all[Math.max(0, Math.min(all.length - 1, all.indexOf(current) + steps))];
    }

    // `v` in whole percents (0.01), within 0..to
    function snapped(v: real, to: real): real {
        return Math.max(0, Math.min(to, Math.round(v * 100) / 100));
    }

    // `steps` times `step` from `value`, landing on a multiple of `step`; -1 for no move: no steps, or up from
    // a value at or past `to` (boosted by another mixer: it stays)
    function by(value: real, steps: int, step: real, to: real): real {
        if (steps === 0 || steps > 0 && value >= to)
            return -1;
        return snapped(Math.round((Math.min(to, value) + steps * step) / step) * step, to);
    }
}

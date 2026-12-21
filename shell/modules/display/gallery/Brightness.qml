pragma Singleton

import QtQuick
import Quickshell

import qs.services

import "Links.js" as Links

// Gallery fixture for modules/display/Brightness.qml: the world's displays
// and keyboard light (Fixture, in qs.services) as plain objects { kind,
// label, output, level, target, max, waiting, linked }; nothing is
// written: the setters only add to `calls`, a linked display's move with
// the level each linked display would go to (Links.js, as the real one).
//
// world.brightness: { displays: [{ label, output, level, max, waiting,
// linked }], keyboard: { level, max } | null } (output "", max 100,
// waiting and linked false when left out; a keyboard light's max 2)
Singleton {
    id: root

    readonly property var data: Fixture.world.brightness ?? {}

    readonly property var displays: (data.displays ?? []).map(d => root.device("backlight", d.label, d.output ?? "", d.level, d.max ?? 100, d.waiting ?? false, d.linked ?? false))
    readonly property var keyboard: data.keyboard ? device("leds", "Keyboard", "", data.keyboard.level, data.keyboard.max ?? 2, false, false) : null

    property bool viewing: false
    property real linkShift: 0

    // The setters called, oldest first: { fn (its name), args (an array; a
    // display by its label) }
    property var calls: []

    function called(fn: string, args: var): void {
        calls = calls.concat([
            {
                fn: fn,
                args: args
            }
        ]);
    }

    function device(kind: string, label: string, output: string, level: real, max: int, waiting: bool, linked: bool): var {
        return {
            kind: kind,
            label: label,
            output: output,
            level: level,
            target: Math.round(level * max),
            max: max,
            waiting: waiting,
            linked: linked,
            linkLevel: NaN
        };
    }

    function levelOf(d: var, raw: int): real {
        return d && d.max > 0 ? Math.max(0, Math.min(raw, d.max)) / d.max : 0;
    }

    function setLevel(d: var, level: real): void {
        called("setLevel", [d?.label, level]);
    }

    function lead(d: var, level: real): void {
        if (!displays.includes(d) || !d.linked) {
            setLevel(d, level);
            return;
        }
        const linked = displays.filter(o => o.linked);
        const moved = Links.move(linked, d, level, 0, linkShift);
        linkShift = moved.shift;
        linked.forEach((o, i) => setLevel(o, moved.levels[i]));
    }

    function setLinked(d: var, on: bool): void {
        called("setLinked", [d?.label, on]);
    }

    function step(dir: int, output: string): var {
        return null;
    }

    function setPercent(percent: int, output: string): var {
        return null;
    }

    function stepKeyboard(dir: int): var {
        return null;
    }

    function describe(): string {
        return "";
    }
}

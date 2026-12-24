pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.services
import qs.settings

import "LevelStep.js" as LevelStep
import "Links.js" as Links

// Gallery fixture for Brightness.qml: the world's displays and keyboard light (Fixture) as plain objects
// { kind, label, output, level, target, max, linked }; nothing is written: the setters only add
// to `calls`, a linked display's move with each linked display's level (Links.js, as the real one).
// world.brightness: { displays: [{ label, output, level, max, linked }], keyboard: { level,
// max } | null } (output "", max 100, linked false when left out; a keyboard light's max 2)
Singleton {
    id: root

    readonly property var data: Fixture.world.brightness ?? {}

    readonly property var displays: (data.displays ?? []).map(d => root.device("backlight", d.label, d.output ?? "", d.level, d.max ?? 100, d.linked ?? false))
    readonly property var keyboard: data.keyboard ? device("leds", "Keyboard", "", data.keyboard.level, data.keyboard.max ?? 2, false) : null

    property bool viewing: false
    property real linkShift: 0
    readonly property real levelStep: LevelStep.of(Settings)

    // Oldest first: { fn, args (an array; a display by its label) }
    property var calls: []

    function called(fn: string, args: var): void {
        calls = calls.concat([
            {
                fn: fn,
                args: args
            }
        ]);
    }

    function device(kind: string, label: string, output: string, level: real, max: int, linked: bool): var {
        return {
            kind: kind,
            label: label,
            output: output,
            level: level,
            target: Math.round(level * max),
            max: max,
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
        Links.lead(root, d, level, 0);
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

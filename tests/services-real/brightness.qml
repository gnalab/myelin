//@ pragma StateDir $BASE/myelin
// The real Brightness singleton over a fake sysfs backlight (max 200, floor raw 2) and one DDC monitor on DP-1,
// both linear (display.exponent 1): lead() and a key's change() on linked displays, and the key's peek
// (Main.peekBrightness) naming the display's output. Then display.exponent 4: the backlight's curve over
// lowest..max, flattened (pure calls), and percent 0 and a drag to the start at the floor.
import QtQuick
import Quickshell

import qs.island
import qs.modules.display
import qs.settings
import qs.testlib

ShellRoot {
    id: root

    readonly property string sysfs: Quickshell.env("MYELIN_SYSFS")
    readonly property string ddc: Quickshell.env("FAKE_DDC_DIR")
    readonly property var panel: Brightness.displays.find(d => d.kind === "backlight") ?? null
    readonly property var monitor: Brightness.displays.find(d => d.kind === "ddc") ?? null

    // The module's runtime: the brightness keys' peeks
    Main {
        id: displayMain
    }

    Runner {
        id: t

        prefix: "brightness: "

        // What the fake devices hold: { panel, monitor } (raw), once read
        property var files: null

        function readFiles(): var {
            const p = run(`cat "${root.sysfs}/class/backlight/intel_backlight/brightness"`);
            const m = run(`cat "${root.ddc}/cur"`);
            files = {
                p: p,
                m: m
            };
            return waitFor(() => p.done && m.done, 5000, "the devices read");
        }

        function held(): var {
            return {
                panel: Number(files.p.out.trim()),
                monitor: Number(files.m.out.trim())
            };
        }

        steps: [() => t.waitFor(() => root.panel !== null && root.monitor !== null && root.monitor.max > 0 && !root.monitor.busy, 20000, "the backlight and the DDC monitor"), () => {
                t.check("found: the backlight and the monitor", [root.panel.label, root.monitor.label, root.monitor.output], ["Built-in", "LG HDR 4K", "DP-1"]);
                t.check("found: their values", [root.panel.raw, root.monitor.raw], [89, 40]);
                // Unlinked: the backlight moves alone
                Brightness.lead(root.panel, 0.5);
                return t.waitFor(() => root.panel.raw === 101 && !root.panel.busy, 5000, "the backlight at 101");
            }, () => t.readFiles(), () => {
                t.check("unlinked: the backlight alone moved (0.5 of its floor 2 to 200)", t.held(), {
                    panel: 101,
                    monitor: 40
                });
                t.check("unlinked: the monitor not asked", root.monitor.target, 40);
                // Linked: the monitor from 0.4 to 0.6, the backlight by as much, 0.5 to 0.7
                Brightness.setLinked(root.panel, true);
                Brightness.setLinked(root.monitor, true);
                Brightness.lead(root.monitor, 0.6);
                return t.waitFor(() => root.panel.raw === 141 && root.monitor.raw === 60 && root.monitor.wanted < 0 && !root.panel.busy && !root.monitor.busy, 10000, "both moved");
            }, () => t.readFiles(), () => {
                t.check("linked: lead() moves the other by as much", t.held(), {
                    panel: 141,
                    monitor: 60
                });
                // A brightness key on DP-1: the monitor leads one step (5), the backlight follows; peek names DP-1
                displayMain.peekBrightness("brightness", Brightness.step(1, "DP-1"));
                t.check("key: its peek", IslandState.peekKind, "brightness");
                t.check("key: the peek names the display's output", IslandState.peekData.output, "DP-1");
                return t.waitFor(() => root.panel.raw === 151 && root.monitor.raw === 65 && root.monitor.wanted < 0 && !root.panel.busy && !root.monitor.busy, 10000, "both stepped");
            }, () => t.readFiles(), () => {
                t.check("key: change() leads with the linked one, the other follows", t.held(), {
                    panel: 151,
                    monitor: 65
                });
                const r = t.run(`: > "${root.ddc}/calls"`);
                return t.waitFor(() => r.done, 5000, "the calls cleared");
            }, () => {
                // A drag: a change every 100 ms; the first is written at once, the newest after the write
                Brightness.lead(root.monitor, 0.70);
                return t.hold(100);
            }, () => {
                Brightness.lead(root.monitor, 0.72);
                return t.hold(100);
            }, () => {
                Brightness.lead(root.monitor, 0.74);
                return t.hold(100);
            }, () => {
                const r = t.run(`cat "${root.ddc}/calls"`);
                t.files = {
                    c: r
                };
                return t.waitFor(() => r.done, 5000, "the calls read");
            }, () => {
                t.check("drag: written while dragging", t.files.c.out.trim().split("\n").filter(l => l.includes("setvcp")), ["--bus 5 --skip-ddc-checks --noverify setvcp 10 70"]);
                return t.waitFor(() => root.monitor.raw === 74 && root.monitor.wanted < 0 && !root.monitor.busy, 10000, "the drag's end written");
            }, () => {
                const r = t.run(`grep setvcp "${root.ddc}/calls"`);
                t.files = {
                    c: r
                };
                return t.waitFor(() => r.done, 5000, "the calls read");
            }, () => {
                t.check("drag: the newest value next, the one between skipped", t.files.c.out.trim().split("\n").map(l => l.split(" ").pop()), ["70", "74"]);
                // The floor (display.min 1 of 200, linear): level 0; a raw value under it reads 0
                t.check("floor: lowest, its level, under it, level 0's raw", [Brightness.lowest(root.panel), Brightness.levelOf(root.panel, 2), Brightness.levelOf(root.panel, 0), Brightness.rawOf(root.panel, 0)], [2, 0, 0, 2]);
                t.check("set display.exponent 4", Settings.setOverride("display.exponent", 4), "");
                return t.waitFor(() => Settings.values.display.exponent === 4, 5000, "display.exponent 4");
            }, () => {
                // Pure calls on a max-100 backlight, display.step 5, display.min 1: floor raw 1
                const d = {
                    kind: "backlight",
                    max: 100,
                    target: 1
                };
                const level = raw => Brightness.levelOf(d, raw);
                t.check("e 4, max 100: the floor", Brightness.lowest(d), 1);
                const e = Brightness.exponentOf(d);
                t.ok("e 4, max 100: flattened to ln 99 / ln 20 (about 1.53)", Math.abs(e - Math.log(99) / Math.log(20)) < 1e-9, e);
                t.check("e 4, max 100: the ends", [level(1), level(100), Brightness.rawOf(d, 0), Brightness.rawOf(d, 1)], [0, 1, 1, 100]);
                t.check("e 4, max 100: under the floor reads 0", level(0), 0);
                const up = Brightness.stepRaw(d, 1);
                t.check("e 4, max 100: a step up from the floor moves one raw", up, 2);
                t.ok("e 4, max 100: and reads at most 5 %", level(up) <= 0.05 + 1e-9, level(up));
                t.check("e 4, max 100: a step down at the floor stays", Brightness.stepRaw(d, -1), 1);
                const steps = [1];
                for (let i = 0; i < 6; i++) {
                    d.target = steps[steps.length - 1];
                    steps.push(Brightness.stepRaw(d, 1));
                }
                t.check("e 4, max 100: six steps up from the floor", steps, [1, 2, 4, 7, 10, 13, 17]);
                const off = [];
                for (let raw = 1; raw <= 100; raw++) {
                    if (Brightness.rawOf(d, level(raw)) !== raw)
                        off.push(raw);
                }
                t.check("e 4, max 100: raw -> level -> raw over 1..100", off, []);
                const big = Brightness.exponentOf({
                    kind: "backlight",
                    max: 96000
                });
                t.ok("e 4, max 96000: still a curve (about 3.83)", big > 3.8 && big < 3.85, big);
                t.check("e 4, max 10: fewer raw steps than key steps, linear", Brightness.exponentOf({
                    kind: "backlight",
                    max: 10
                }), 1);
                t.check("e 4, max 1000: display.min 1 through display.exponent 4 is under one raw: the floor 1", Brightness.lowest({
                    kind: "backlight",
                    max: 1000
                }), 1);
                const one = {
                    kind: "backlight",
                    max: 1,
                    target: 1
                };
                t.check("max 1 (nothing above the floor): lowest, levels, raws, steps", [Brightness.lowest(one), Brightness.levelOf(one, 1), Brightness.levelOf(one, 0), Brightness.rawOf(one, 0), Brightness.rawOf(one, 1), Brightness.stepRaw(one, 1), Brightness.stepRaw(one, -1)], [1, 1, 1, 1, 1, 1, 1]);
                // The real panel: percent 0 (IPC) sets the floor, raw 1 of 200
                Brightness.setLinked(root.panel, false);
                Brightness.setLinked(root.monitor, false);
                Brightness.setPercent(0, "");
                return t.waitFor(() => root.panel.raw === 1 && root.monitor.raw === 0 && !root.panel.busy && !root.monitor.busy, 10000, "both at 0 %");
            }, () => t.readFiles(), () => {
                t.check("percent 0: the backlight at its floor, the monitor at 0", t.held(), {
                    panel: 1,
                    monitor: 0
                });
                Brightness.lead(root.panel, 0.5);
                return t.waitFor(() => root.panel.raw > 1 && root.panel.wanted < 0 && !root.panel.busy, 5000, "the backlight up");
            }, () => {
                // A drag to the bar's start
                Brightness.lead(root.panel, 0);
                return t.waitFor(() => root.panel.raw === 1 && root.panel.wanted < 0 && !root.panel.busy, 5000, "the backlight at its floor");
            }, () => t.readFiles(), () => t.check("drag to the start: the floor, raw 1", t.held().panel, 1)]
    }
}

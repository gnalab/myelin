//@ pragma StateDir $BASE/myelin
// The real Brightness singleton over a fake sysfs backlight and one DDC monitor on DP-1, both linear
// (display.exponent 1): lead() and a key's change() on linked displays, and the key's peek
// (Main.peekBrightness) naming the display's output.
import QtQuick
import Quickshell

import qs.island
import qs.modules.display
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
                return t.waitFor(() => root.panel.raw === 100 && !root.panel.busy, 5000, "the backlight at 100");
            }, () => t.readFiles(), () => {
                t.check("unlinked: the backlight alone moved", t.held(), {
                    panel: 100,
                    monitor: 40
                });
                t.check("unlinked: the monitor not asked", root.monitor.target, 40);
                // Linked: the monitor from 0.4 to 0.6, the backlight by as much, 0.5 to 0.7
                Brightness.setLinked(root.panel, true);
                Brightness.setLinked(root.monitor, true);
                Brightness.lead(root.monitor, 0.6);
                return t.waitFor(() => root.panel.raw === 140 && root.monitor.raw === 60 && root.monitor.wanted < 0 && !root.panel.busy && !root.monitor.busy, 10000, "both moved");
            }, () => t.readFiles(), () => {
                t.check("linked: lead() moves the other by as much", t.held(), {
                    panel: 140,
                    monitor: 60
                });
                // A brightness key on DP-1: the monitor leads one step (5), the backlight follows; peek names DP-1
                displayMain.peekBrightness("brightness", Brightness.step(1, "DP-1"));
                t.check("key: its peek", IslandState.peekKind, "brightness");
                t.check("key: the peek names the display's output", IslandState.peekData.output, "DP-1");
                return t.waitFor(() => root.panel.raw === 150 && root.monitor.raw === 65 && root.monitor.wanted < 0 && !root.panel.busy && !root.monitor.busy, 10000, "both stepped");
            }, () => t.readFiles(), () => {
                t.check("key: change() leads with the linked one, the other follows", t.held(), {
                    panel: 150,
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
            }, () => t.check("drag: the newest value next, the one between skipped", t.files.c.out.trim().split("\n").map(l => l.split(" ").pop()), ["70", "74"])]
    }
}

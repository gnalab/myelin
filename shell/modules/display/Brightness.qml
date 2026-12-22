pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import qs.lib
import qs.services

import "Links.js" as Links
import "Outputs.js" as Outputs

// Brightness of the displays and of the keyboard light.
//
// - Built-in panel: one backlight from /sys/class/backlight (type firmware
//   before platform before raw; max_brightness 0 and ddcci* skipped: DDC
//   covers those monitors). Its output is the first monitor named eDP*,
//   LVDS* or DSI*.
// - Keyboard light: the first /sys/class/leds/*::kbd_backlight.
// - External monitors (display.ddc): DDC/CI VCP 10 through ddcutil, one
//   display per monitor that answers. Needs read/write access to /dev/i2c-*
//   (NixOS: hardware.i2c.enable); without it one warning, no DDC displays.
//
// Sysfs devices are written with `brightnessctl -q -d <name> set <raw>`: it
// writes the file when udev lets the user, else asks logind, which refuses
// while another session is in the foreground. Reads stay on sysfs; the scan
// picks the backlight itself (brightnessctl doesn't tell its type).
//
// Levels are 0..1. The backlight follows display.exponent like brightnessctl
// -e (level = (raw/max)^(1/exponent)), never below display.min nor one raw
// step (never black); DDC and the keyboard light are linear. A step
// (display.step percent) that would change nothing moves one raw unit; a
// keyboard light with at most 10 steps moves one step.
//
// Writes: one per device at a time, only the newest waiting value kept; the
// asked value (`wanted`) shows at once. DDC writes wait ddcSettle ms after
// the last change, and `waiting` holds until the monitor answered. A read is
// dropped while a write runs or waits, or when it started before the last
// change (`generation`). A failed write drops `wanted` and reads again. DDC
// jobs of one bus run one at a time; `ddcutil detect` waits for every bus
// and holds new jobs until it ends.
//
// Outside changes: sysfs is watched and polled every second; DDC (slow bus)
// is read at start, after a rescan, on opening the Look panel and after a
// failed write. They move the sliders but never peek: only the key
// functions return a display to peek.
//
// Linking (`linked`, per display until restart): lead() on a linked display
// moves every other linked one by as much, within its range, each keeping
// its offset (Links.js). The keys follow it: the linked target on their
// output (else the first) leads, whatever display.keys says.
//
// Rescans: at start, 2 s after the monitors change (again 10 s later while a
// monitor has no display: DDC answers late after a plug-in), and when
// display.ddc changes. Only while the module is on (`live`): off, it scans
// and polls nothing and drops its DDC monitors.
Singleton {
    id: root

    // The display module is on (display.enable)
    readonly property bool live: Settings.moduleOn("display")

    // Backlight and keyboard light (Device objects)
    property var sysDevices: []
    // DDC monitors, by bus number
    property var ddcDevices: []
    readonly property var devices: sysDevices.concat(ddcDevices)

    // The displays the Look panel shows: the backlight, then the DDC
    // monitors that were read at least once (max known)
    readonly property var displays: devices.filter(d => d.kind !== "leds" && d.max > 0)
    readonly property var keyboard: sysDevices.find(d => d.kind === "leds" && d.max > 0) ?? null

    // The Look panel shows the displays (DisplaySection sets it): DDC
    // monitors are read again
    property bool viewing: false

    // A DDC write waits this long after the last change (a drag's end)
    readonly property int ddcSettle: 250

    // How far the linked displays moved since the first of them was linked
    // (a level; Links.js)
    property real linkShift: 0

    // A detect is due: it starts once every bus is idle; new DDC jobs wait
    property bool detectWanted: false
    // The monitors changed: after that rescan, check for monitors without a
    // display (see lateRescan)
    property bool hotplugCheck: false

    // One display or the keyboard light
    component Device: QtObject {
        id: device

        // "backlight", "leds" or "ddc"
        required property string kind
        // sysfs folder name, or the I2C bus number
        required property string name
        // sysfs folder ("" for DDC)
        property string dir: ""
        // Wayland output name ("" when unknown)
        property string output: ""
        // "Built-in", "Keyboard", or a monitor's model (else its output or bus)
        property string label: ""
        // 0 while unknown (a DDC monitor not read yet)
        property int max: 0
        // The last value read (or written)
        property int raw: 0
        // A value asked for and not written yet (-1: none); shown at once
        property int wanted: -1
        // The newest value waiting for the running write to end (-1: none)
        property int pending: -1
        // DDC: a getvcp is due
        property bool readWanted: false
        // Moves with the other linked displays (setLinked())
        property bool linked: false
        // Linked: its level when it joined, less linkShift then (Links.js);
        // NaN while it isn't linked
        property real linkLevel: NaN
        // Bumped by every change asked for; a read started before it is stale
        property int generation: 0

        readonly property int target: wanted >= 0 ? wanted : raw
        readonly property real level: root.levelOf(device, target)
        readonly property bool busy: job.running
        // DDC: a value asked for that the monitor hasn't taken yet (the
        // view shows "…")
        readonly property bool waiting: kind === "ddc" && wanted >= 0

        // The running job: "set" or "get", its value and the generation it
        // started at
        property string jobKind: ""
        property int jobValue: 0
        property int jobGen: 0
        property int jobCode: -1
        readonly property string jobOut: jobStdout.text
        readonly property string jobErr: jobStderr.text

        property Process job: Process {
            stdout: StdioCollector {
                id: jobStdout
            }
            stderr: StdioCollector {
                id: jobStderr
            }
            onExited: code => device.jobCode = code
            onRunningChanged: if (!running)
                root.jobDone(device)
        }

        // DDC: the write waits until the changes stop
        property Timer settle: Timer {
            interval: root.ddcSettle
            onTriggered: root.kick(device)
        }

        // Read on demand (readSysfs: reload() then text()), so a read can't
        // overlap a write's bookkeeping; the watch only signals.
        property FileView view: FileView {
            path: device.dir === "" ? "" : device.dir + (device.kind === "leds" ? "/brightness" : "/actual_brightness")
            preload: false
            blockAllReads: true
            watchChanges: device.dir !== ""
            printErrors: false
            onFileChanged: root.readSysfs(device)
        }
    }

    Component {
        id: deviceComponent

        Device {}
    }

    function exponentOf(d: var): real {
        return d.kind === "backlight" ? Settings.values.display.exponent : 1;
    }

    // The lowest raw value a write may set: for the backlight display.min
    // through the curve and at least 1 (never black)
    function lowest(d: var): int {
        if (d.kind !== "backlight")
            return 0;
        return Math.min(Math.max(1, curveRaw(d, Settings.values.display.min / 100)), d.max);
    }

    function clampRaw(d: var, v: int): int {
        return Math.max(lowest(d), Math.min(d.max, v));
    }

    // Raw value -> level 0..1 (brightnessctl's val_to_percent / 100)
    function levelOf(d: var, raw: int): real {
        if (!d || d.max <= 0)
            return 0;
        return Math.pow(Math.max(0, Math.min(raw, d.max)) / d.max, 1 / exponentOf(d));
    }

    // Level 0..1 -> raw value (brightnessctl's percent_to_val)
    function curveRaw(d: var, level: real): int {
        return Math.round(Math.pow(Math.max(0, Math.min(1, level)), exponentOf(d)) * d.max);
    }

    // The same, clamped to [lowest, max]
    function rawOf(d: var, level: real): int {
        return clampRaw(d, curveRaw(d, level));
    }

    // One step up (dir 1) or down (-1) from the value asked for last, else
    // the one read; brightnessctl's relative step
    function stepRaw(d: var, dir: int): int {
        const cur = d.target;
        let mod = dir;
        if (!(d.kind === "leds" && d.max <= 10)) {
            const e = exponentOf(d);
            const percent = Math.pow(cur / d.max, 1 / e) * 100;
            mod = Math.round(Math.pow(Math.max(0, percent + dir * Settings.values.display.step) / 100, e) * d.max) - cur;
            if (mod === 0)
                mod = dir;
        }
        return clampRaw(d, cur + mod);
    }

    function alive(d: var): bool {
        return d !== null && devices.includes(d);
    }

    // Asks for a raw value: shown at once, written when the device is free.
    // False when it is what the device has (or is about to get) already.
    function setRaw(d: var, v: int): bool {
        if (!alive(d) || d.max <= 0 || v === d.target)
            return false;
        d.wanted = v;
        d.pending = v;
        d.generation++;
        if (d.kind === "ddc")
            d.settle.restart();
        else
            kick(d);
        return true;
    }

    // One display alone (linking aside)
    function setLevel(d: var, level: real): void {
        if (alive(d) && d.max > 0)
            setRaw(d, rawOf(d, level));
    }

    // A display's row in the Look panel, and the keys: `d` to `level`, and
    // when `d` is linked every other linked display by as much as `d` moved
    function lead(d: var, level: real): void {
        Links.lead(root, d, level, d ? levelOf(d, lowest(d)) : 0);
    }

    // Links `d` with the other linked displays (it joins at its level) or
    // takes it out; with none linked the group starts again
    function setLinked(d: var, on: bool): void {
        if (!displays.includes(d) || d.linked === on)
            return;
        d.linked = on;
        d.linkLevel = on ? d.level - linkShift : NaN;
        if (!displays.some(o => o.linked))
            linkShift = 0;
    }

    // The displays the keys change: all, or with display.keys "focused"
    // the ones on `output` (all when none is there)
    function keyTargets(output: string): var {
        if (Settings.values.display.keys !== "focused")
            return displays;
        const there = displays.filter(d => Outputs.onOutput(d, output));
        return there.length > 0 ? there : displays;
    }

    // Applies `f(display)` (a raw value) to the key targets; a linked one
    // on `output` (else the first linked target) leads the linked group.
    // Returns the display to peek: the changed one on `output`, else the
    // first changed, else the one on `output`, else the first; null without
    // displays.
    function change(output: string, f: var): var {
        const targets = keyTargets(output);
        const leader = Outputs.onOutputOrFirst(targets.filter(d => d.linked), output);
        const linked = displays.filter(d => d.linked);
        let first = null;
        let focused = null;
        const changed = d => {
            first = first ?? d;
            if (Outputs.onOutput(d, output))
                focused = focused ?? d;
        };
        if (leader !== null) {
            const was = linked.map(d => d.target);
            lead(leader, levelOf(leader, f(leader)));
            linked.forEach((d, i) => {
                if (d.target !== was[i])
                    changed(d);
            });
        }
        for (const d of targets) {
            if (!d.linked && setRaw(d, f(d)))
                changed(d);
        }
        return focused ?? first ?? Outputs.onOutputOrFirst(targets, output);
    }

    // Brightness keys: one step; `output` is the focused one
    function step(dir: int, output: string): var {
        return change(output, d => stepRaw(d, dir));
    }

    // Brightness keys: a level in percent (through the curve, like
    // `brightnessctl -e set 50%`)
    function setPercent(percent: int, output: string): var {
        const level = Math.max(0, Math.min(100, percent)) / 100;
        return change(output, d => rawOf(d, level));
    }

    // Keyboard light keys: one step; returns the keyboard light, or null
    function stepKeyboard(dir: int): var {
        const k = keyboard;
        if (k === null)
            return null;
        setRaw(k, stepRaw(k, dir));
        return k;
    }

    // One line per display and the keyboard light: "<label> <percent>%"
    function describe(): string {
        const lines = displays.map(d => `${Outputs.nameOf(d, " (", ")")} ${Format.percent(d.level)}`);
        if (keyboard !== null)
            lines.push(`Keyboard ${Format.percent(keyboard.level)}`);
        return lines.join("\n");
    }

    // A warning logged once per key (Log, tag "brightness")
    function warnOnce(key: string, text: string): void {
        Log.warnOnce("brightness", key, text);
    }

    // Starts the device's next job when it is free: the waiting write, else
    // (DDC) a due read. DDC jobs wait while a detect is due or running, and
    // while the changes asked for still settle.
    function kick(d: var): void {
        if (!alive(d) || d.job.running || d.settle.running)
            return;
        if (d.kind === "ddc" && (detectWanted || detect.running))
            return;
        if (d.pending >= 0) {
            const v = d.pending;
            d.pending = -1;
            run(d, "set", v);
        } else if (d.kind === "ddc" && d.readWanted) {
            d.readWanted = false;
            run(d, "get", 0);
        }
    }

    function run(d: var, kind: string, v: int): void {
        d.jobKind = kind;
        d.jobValue = v;
        d.jobGen = d.generation;
        d.jobCode = -1;
        if (d.kind === "ddc")
            d.job.command = kind === "get" ? ["ddcutil", "--bus", d.name, "--brief", "getvcp", "10"] : ["ddcutil", "--bus", d.name, "--noverify", "setvcp", "10", String(v)];
        else
            d.job.command = ["brightnessctl", "-q", "-d", d.name, "set", String(v)];
        d.job.running = true;
    }

    // A job ended (or never started: jobCode stays -1)
    function jobDone(d: var): void {
        const kind = d.jobKind;
        if (kind === "")
            return;
        d.jobKind = "";
        const code = d.jobCode;
        const err = d.jobErr.trim();
        if (kind === "set") {
            if (code === 0) {
                // A newer value waiting keeps `wanted`
                if (d.pending < 0) {
                    d.raw = d.jobValue;
                    d.wanted = -1;
                }
            } else {
                writeFailed(d, code, err);
                d.wanted = -1;
                d.pending = -1;
                if (d.kind === "ddc")
                    d.readWanted = true;
                else
                    Qt.callLater(() => root.readSysfs(d));
            }
        } else if (kind === "get") {
            const m = /^VCP 10 C (\d+) (\d+)/m.exec(d.jobOut);
            // A failed read (a monitor in standby doesn't answer) keeps the
            // display and its last value, without a warning
            if (code === 0 && m && Number(m[2]) > 0 && d.generation === d.jobGen && d.wanted < 0 && d.pending < 0) {
                d.max = Number(m[2]);
                d.raw = Math.min(Number(m[1]), d.max);
            } else if (code === -1) {
                warnOnce("ddcutil-missing", "ddcutil not found; no external monitors");
            }
        }
        if (d.kind === "ddc" && detectWanted)
            Qt.callLater(tryDetect);
        else
            Qt.callLater(() => root.kick(d));
    }

    function writeFailed(d: var, code: int, err: string): void {
        if (code === -1) {
            if (d.kind === "ddc")
                warnOnce("ddcutil-missing", "ddcutil not found; no external monitors");
            else
                warnOnce("brightnessctl-missing", "brightnessctl not found; can't set the built-in display's or the keyboard light's brightness");
            return;
        }
        if (d.kind === "ddc") {
            warnOnce("ddc-" + d.name, `setting ${d.label} (bus ${d.name}) failed: ${err || "exit " + code}`);
            return;
        }
        // brightnessctl reports logind's refusal (another session in the
        // foreground) as "Permission denied" like any other: one warning per
        // error text
        warnOnce(d.kind + "-" + err, `setting ${d.name} with brightnessctl failed: ${err || "exit " + code}`);
    }

    // Reads a backlight or keyboard light file, unless a write runs or waits
    function readSysfs(d: var): void {
        if (!alive(d) || d.kind === "ddc" || d.job.running || d.pending >= 0 || d.wanted >= 0)
            return;
        d.view.reload();
        const v = parseInt(d.view.text(), 10);
        if (!isNaN(v) && v >= 0)
            d.raw = Math.min(v, d.max);
    }

    // Everything read again: sysfs at once, DDC through the bus queues
    function refresh(): void {
        for (const d of sysDevices)
            readSysfs(d);
        for (const d of ddcDevices) {
            d.readWanted = true;
            kick(d);
        }
    }

    // The built-in panel's output: the first monitor named eDP*, LVDS* or DSI*
    function builtInOutput(): string {
        for (const s of Quickshell.screens) {
            if (/^(eDP|LVDS|DSI)/.test(s.name))
                return s.name;
        }
        return "";
    }

    function rescan(): void {
        if (!live) {
            dropDdc();
            return;
        }
        scan.run();
        rescanDdc();
    }

    function rescanDdc(): void {
        if (!live || !Settings.values.display.ddc) {
            dropDdc();
            return;
        }
        detectWanted = true;
        tryDetect();
    }

    // Starts the due detect once every bus is idle
    function tryDetect(): void {
        if (!detectWanted || detect.running || ddcDevices.some(d => d.job.running))
            return;
        detectWanted = false;
        detect.running = true;
    }

    function dropDdc(): void {
        const old = ddcDevices;
        ddcDevices = [];
        for (const d of old)
            d.destroy();
    }

    // The scan's lines: "<backlight|leds> <type|-> <max> <current> <name>"
    function scanned(text: string): void {
        const found = [];
        for (const line of text.split("\n")) {
            const f = line.split(" ");
            if (f.length < 5)
                continue;
            const max = parseInt(f[2], 10);
            const cur = parseInt(f[3], 10);
            const name = f.slice(4).join(" ");
            if (!(max > 0) || name === "")
                continue;
            if (f[0] === "backlight" && name.startsWith("ddcci"))
                continue;
            found.push({
                kind: f[0],
                type: f[1],
                max: max,
                cur: isNaN(cur) ? 0 : cur,
                name: name
            });
        }
        const rank = b => {
            const i = ["firmware", "platform", "raw"].indexOf(b.type);
            return i < 0 ? 3 : i;
        };
        // sort() is stable: equal types keep the folder order
        const backlight = found.filter(b => b.kind === "backlight").sort((a, b) => rank(a) - rank(b))[0];
        const leds = found.find(b => b.kind === "leds");
        const want = [backlight, leds].filter(b => b !== undefined);

        const output = builtInOutput();
        const next = [];
        for (const w of want) {
            let d = sysDevices.find(o => o.kind === w.kind && o.name === w.name);
            if (!d) {
                d = deviceComponent.createObject(root, {
                    kind: w.kind,
                    name: w.name,
                    dir: `${Paths.sysfs}/class/${w.kind}/${w.name}`,
                    raw: Math.min(w.cur, w.max)
                });
            }
            d.max = w.max;
            d.output = w.kind === "backlight" ? output : "";
            d.label = w.kind === "leds" ? "Keyboard" : "Built-in";
            next.push(d);
        }
        const gone = sysDevices.filter(d => !next.includes(d));
        sysDevices = next;
        for (const d of gone)
            d.destroy();
    }

    // `ddcutil detect --terse` (or its normal output): the displays that
    // answer, [{ bus, output, model }]. A block starts with "Display <n>";
    // "Invalid display", "Busy display" (the ddcci driver holds it),
    // "Phantom display", "Removed display" and any other unindented line end
    // it. The output is the DRM connector without its "cardN-" prefix
    // (terse: "DRM connector:", normal: "DRM_connector:"); the model is the
    // middle of the terse "Monitor: MFG:MODEL:SERIAL" or the normal "Model:".
    function parseDetect(text: string): var {
        const found = [];
        let cur = null;
        for (const line of text.split("\n")) {
            if (/^\S/.test(line)) {
                cur = /^Display \d+\s*$/.test(line) ? {
                    bus: "",
                    output: "",
                    model: ""
                } : null;
                if (cur !== null)
                    found.push(cur);
                continue;
            }
            if (cur === null)
                continue;
            let m = /^\s+I2C bus:\s+\/dev\/i2c-(\d+)\s*$/.exec(line);
            if (m) {
                cur.bus = m[1];
                continue;
            }
            m = /^\s+DRM[_ ]connector:\s+(\S+)\s*$/.exec(line);
            if (m) {
                const c = /^card\d+-(.+)$/.exec(m[1]);
                cur.output = c ? c[1] : "";
                continue;
            }
            m = /^\s+Monitor:\s+(.*)$/.exec(line);
            if (m) {
                const parts = m[1].split(":");
                cur.model = parts.length >= 3 ? parts.slice(1, -1).join(":").trim() : m[1].trim();
                continue;
            }
            m = /^\s+Model:\s+(.*?)\s*$/.exec(line);
            if (m)
                cur.model = m[1];
        }
        return found.filter(d => d.bus !== "");
    }

    function detected(code: int, out: string, err: string): void {
        if (code === -1) {
            warnOnce("ddcutil-missing", "ddcutil not found; no external monitors");
            return;
        }
        if (/not readable and writable|i2c_dev must be loaded|No \/dev\/i2c devices exist/.test(out + "\n" + err))
            warnOnce("i2c", "ddcutil can't reach the monitors (no access to /dev/i2c-*); on NixOS set hardware.i2c.enable = true (the myelin module does), switch and restart myelin (or reboot). External monitors have no slider meanwhile.");
        // Turned off while it ran
        if (!live || !Settings.values.display.ddc) {
            dropDdc();
            return;
        }
        const found = parseDetect(out);
        const next = [];
        for (const f of found) {
            let d = ddcDevices.find(o => o.name === f.bus);
            if (!d) {
                d = deviceComponent.createObject(root, {
                    kind: "ddc",
                    name: f.bus
                });
            }
            d.output = f.output;
            d.label = f.model || f.output || "Monitor on bus " + f.bus;
            d.readWanted = true;
            next.push(d);
        }
        next.sort((a, b) => Number(a.name) - Number(b.name));
        const gone = ddcDevices.filter(d => !next.includes(d));
        ddcDevices = next;
        for (const d of gone)
            d.destroy();
        for (const d of next)
            kick(d);
        if (hotplugCheck) {
            hotplugCheck = false;
            // A monitor answers DDC a while after it is plugged in
            for (const s of Quickshell.screens) {
                if (s.name !== "" && !devices.some(d => d.output === s.name)) {
                    lateRescan.restart();
                    break;
                }
            }
        }
    }

    // Opening the view reads everything again after the island's open
    // animation, the DDC monitors one after another: each read starts a
    // ddcutil process, which forks this (big) process on the UI thread and
    // would stutter the morph.
    onViewingChanged: {
        ddcStep.stop();
        if (viewing && live)
            viewRefresh.restart();
        else
            viewRefresh.stop();
    }

    Timer {
        id: viewRefresh

        // Longer than the open morph (200 ms) and its content fade
        interval: 300
        onTriggered: {
            for (const d of root.sysDevices)
                root.readSysfs(d);
            root.ddcQueue = root.ddcDevices.slice();
            ddcStep.restart();
        }
    }

    // DDC monitors still to read after opening, one per step
    property var ddcQueue: []

    Timer {
        id: ddcStep

        interval: 120
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const d = root.ddcQueue.shift();
            if (!d) {
                stop();
                return;
            }
            d.readWanted = true;
            root.kick(d);
        }
    }

    // display.ddc turned on or off (after the first scan)
    readonly property bool ddcOn: Settings.values.display.ddc
    onDdcOnChanged: if (started)
        Qt.callLater(rescanDdc)

    // The display module turned on or off (after the first scan)
    onLiveChanged: {
        if (!live) {
            viewRefresh.stop();
            ddcStep.stop();
        }
        if (started)
            Qt.callLater(rescan);
    }

    // The first scan ran. It waits a turn: created from another binding,
    // this singleton's own bindings (live) may not hold yet in onCompleted.
    property bool started: false

    Component.onCompleted: Qt.callLater(() => {
        root.started = true;
        root.rescan();
    })

    Connections {
        target: Quickshell

        function onScreensChanged(): void {
            root.hotplugCheck = true;
            lateRescan.stop();
            rescanTimer.restart();
        }
    }

    Timer {
        id: rescanTimer

        interval: 2000
        onTriggered: root.rescan()
    }

    Timer {
        id: lateRescan

        interval: 10000
        onTriggered: root.rescanDdc()
    }

    // The fallback for changes the watch misses
    Timer {
        interval: 1000
        repeat: true
        running: root.live && root.sysDevices.length > 0
        onTriggered: {
            for (const d of root.sysDevices)
                root.readSysfs(d);
        }
    }

    // Lists the backlights and keyboard lights with their type, max and
    // current value; names last (they are folder names).
    Job {
        id: scan

        command: ["sh", "-c", 'for d in "$1"/class/backlight/* "$1"/class/leds/*::kbd_backlight; do [ -r "$d/max_brightness" ] || continue; read -r max < "$d/max_brightness" || continue; case $d in */class/leds/*) k=leds f=brightness t=- ;; *) k=backlight f=actual_brightness t=raw; [ -r "$d/type" ] && read -r t < "$d/type" ;; esac; cur=0; [ -r "$d/$f" ] && read -r cur < "$d/$f"; printf "%s %s %s %s %s\\n" "$k" "$t" "$max" "$cur" "${d##*/}"; done', "sh", Paths.sysfs]
        onFinished: (code, out) => root.scanned(out)
    }

    Process {
        id: detect

        property int code: -1

        command: ["ddcutil", "--terse", "detect"]
        onStarted: code = -1
        onExited: c => code = c
        onRunningChanged: {
            if (running)
                return;
            root.detected(code, detectOut.text, detectErr.text);
            code = -1;
            // Jobs held meanwhile, and a detect asked for meanwhile
            if (root.detectWanted)
                root.tryDetect();
            for (const d of root.ddcDevices)
                root.kick(d);
        }

        stdout: StdioCollector {
            id: detectOut
        }
        stderr: StdioCollector {
            id: detectErr
        }
    }
}

pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import qs.lib
import qs.services
import qs.settings

import "LevelStep.js" as LevelStep
import "Links.js" as Links
import "Outputs.js" as Outputs

// Brightness of the backlight and keyboard light (sysfs, written with brightnessctl, which falls back
// to logind) and external monitors (DDC/CI VCP 10 through ddcutil; needs /dev/i2c-* access). Levels
// are 0..1; a backlight's run from its lowest raw value (display.min) to max on a curve like `brightnessctl -e`.
// Only while `live`.
Singleton {
    id: root

    readonly property bool live: Settings.moduleOn("display")

    property var sysDevices: []
    // By bus number
    property var ddcDevices: []
    readonly property var devices: sysDevices.concat(ddcDevices)

    // The backlight, then DDC monitors read at least once
    readonly property var displays: devices.filter(d => d.kind !== "leds" && d.max > 0)
    readonly property var keyboard: sysDevices.find(d => d.kind === "leds" && d.max > 0) ?? null

    // DisplaySection sets it: DDC monitors (not polled) are read on opening
    property bool viewing: false
    // One key step of a level (display.step), 0..1
    readonly property real levelStep: LevelStep.of(Settings)

    // Least time between two DDC writes' starts: the monitor follows a drag, at most ~7 writes a second
    readonly property int ddcGap: 150

    // How far the linked displays moved together (a level; Links.js)
    property real linkShift: 0

    // Starts once every bus is idle; new DDC jobs wait
    property bool detectWanted: false
    // After the rescan, look for monitors without a display (lateRescan)
    property bool hotplugCheck: false

    component Device: QtObject {
        id: device

        required property string kind
        // sysfs folder name, or the I2C bus number
        required property string name
        property string dir: ""
        property string output: ""
        property string label: ""
        // 0 while unknown (a DDC monitor not read yet)
        property int max: 0
        property int raw: 0
        // Asked for, not written yet (-1: none); shown at once
        property int wanted: -1
        // Newest value waiting for the running write (-1: none)
        property int pending: -1
        property bool readWanted: false
        property bool linked: false
        // Its level on joining less linkShift then (Links.js); NaN unlinked
        property real linkLevel: NaN
        // Bumped by every change asked for; a read started before it is stale
        property int generation: 0

        readonly property int target: wanted >= 0 ? wanted : raw
        readonly property real level: root.levelOf(device, target)
        readonly property bool busy: job.running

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

        property Timer settle: Timer {
            interval: root.ddcGap
            onTriggered: root.kick(device)
        }

        // Read on demand (readSysfs) so a read can't overlap a write's bookkeeping; the watch only
        // signals, readSysfs() reloads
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

    // A backlight's curve over lowest..max: display.exponent, flattened to ln(span) / ln(100 / display.step)
    // (at least 1) so one raw step up from the floor is at most one key step; 1 for the rest
    function exponentOf(d: var): real {
        if (d.kind !== "backlight")
            return 1;
        const span = d.max - lowest(d);
        const flat = span > 1 ? Math.log(span) / Math.log(100 / Settings.values.display.step) : 1;
        return Math.min(Settings.values.display.exponent, Math.max(1, flat));
    }

    // The lowest raw value a write may set: the backlight's display.min of max through display.exponent, at
    // least 1 (never black); level 0
    function lowest(d: var): int {
        if (d.kind !== "backlight")
            return 0;
        const raw = Math.round(Math.pow(Settings.values.display.min / 100, Settings.values.display.exponent) * d.max);
        return Math.min(Math.max(1, raw), d.max);
    }

    function clampRaw(d: var, v: int): int {
        return Math.max(lowest(d), Math.min(d.max, v));
    }

    // Raw -> level 0..1 over lowest..max (brightnessctl's val_to_percent / 100); a raw value below the floor
    // reads 0, a device with nothing above its floor 1
    function levelOf(d: var, raw: int): real {
        if (!d || d.max <= 0)
            return 0;
        const lo = lowest(d);
        const span = d.max - lo;
        if (span <= 0)
            return 1;
        return Math.pow((Math.max(lo, Math.min(raw, d.max)) - lo) / span, 1 / exponentOf(d));
    }

    // Level 0..1 -> raw over lowest..max (brightnessctl's percent_to_val)
    function curveRaw(d: var, level: real): int {
        const lo = lowest(d);
        return lo + Math.round(Math.pow(Math.max(0, Math.min(1, level)), exponentOf(d)) * (d.max - lo));
    }

    function rawOf(d: var, level: real): int {
        return clampRaw(d, curveRaw(d, level));
    }

    // One step (dir 1 or -1), like brightnessctl's relative step: display.step on the level, at least one
    // raw unit; a few-step keyboard light moves one
    function stepRaw(d: var, dir: int): int {
        const cur = d.target;
        let mod = dir;
        if (!(d.kind === "leds" && d.max <= 10)) {
            mod = curveRaw(d, levelOf(d, cur) + dir * levelStep) - cur;
            if (mod === 0)
                mod = dir;
        }
        return clampRaw(d, cur + mod);
    }

    function alive(d: var): bool {
        return d !== null && devices.includes(d);
    }

    // Shown at once, written when the device is free (DDC: at once, then the newest value ddcGap ms after
    // the last write started). False when the device has or gets it already.
    function setRaw(d: var, v: int): bool {
        if (!alive(d) || d.max <= 0 || v === d.target)
            return false;
        d.wanted = v;
        d.pending = v;
        d.generation++;
        kick(d);
        return true;
    }

    function setLevel(d: var, level: real): void {
        if (alive(d) && d.max > 0)
            setRaw(d, rawOf(d, level));
    }

    // `d` to `level`; a linked `d` moves every linked display by as much
    function lead(d: var, level: real): void {
        Links.lead(root, d, level, d ? levelOf(d, lowest(d)) : 0);
    }

    function setLinked(d: var, on: bool): void {
        if (!displays.includes(d) || d.linked === on)
            return;
        d.linked = on;
        d.linkLevel = on ? d.level - linkShift : NaN;
        if (!displays.some(o => o.linked))
            linkShift = 0;
    }

    // All displays, or under display.keys "focused" those on `output` (all when none)
    function keyTargets(output: string): var {
        if (Settings.values.display.keys !== "focused")
            return displays;
        const there = displays.filter(d => Outputs.onOutput(d, output));
        return there.length > 0 ? there : displays;
    }

    // `f(display)` gives a raw value for each key target; a linked one on `output` (else the first)
    // leads the linked group. Returns the display to peek.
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

    function step(dir: int, output: string): var {
        return change(output, d => stepRaw(d, dir));
    }

    // Through the curve, like `brightnessctl -e set 50%`; a backlight's 0 is its floor
    function setPercent(percent: int, output: string): var {
        const level = Math.max(0, Math.min(100, percent)) / 100;
        return change(output, d => rawOf(d, level));
    }

    function stepKeyboard(dir: int): var {
        const k = keyboard;
        if (k === null)
            return null;
        setRaw(k, stepRaw(k, dir));
        return k;
    }

    function describe(): string {
        const lines = displays.map(d => `${Outputs.nameOf(d, " (", ")")} ${Format.percent(d.level)}`);
        if (keyboard !== null)
            lines.push(`Keyboard ${Format.percent(keyboard.level)}`);
        return lines.join("\n");
    }

    function warnOnce(key: string, text: string): void {
        Log.warnOnce("brightness", key, text);
    }

    // The waiting write, else (DDC) a due read. DDC jobs wait for a detect and for ddcGap after a write;
    // one job per device; detect waits for every bus.
    function kick(d: var): void {
        if (!alive(d) || d.job.running || d.settle.running)
            return;
        if (d.kind === "ddc" && (detectWanted || detect.busy))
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
        // --skip-ddc-checks: ddcutil's per-run checks cost more DDC round trips than the command
        if (d.kind === "ddc") {
            d.job.command = kind === "get" ? ["ddcutil", "--bus", d.name, "--skip-ddc-checks", "--brief", "getvcp", "10"] : ["ddcutil", "--bus", d.name, "--skip-ddc-checks", "--noverify", "setvcp", "10", String(v)];
            if (kind === "set")
                d.settle.restart();
        } else
            d.job.command = ["brightnessctl", "-q", "-d", d.name, "set", String(v)];
        d.job.running = true;
    }

    // Also when it never started: jobCode stays -1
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
            // A monitor in standby doesn't answer: keep its last value, no warning
            if (code === 0 && m && Number(m[2]) > 0 && d.generation === d.jobGen && d.wanted < 0 && d.pending < 0) {
                d.max = Number(m[2]);
                d.raw = Math.min(Number(m[1]), d.max);
            } else if (code === -1) {
                notStarted("ddcutil", "no external monitors");
            }
        }
        if (d.kind === "ddc" && detectWanted)
            Qt.callLater(tryDetect);
        else
            Qt.callLater(() => root.kick(d));
    }

    // Tools warned at start for a tool not on PATH, so only a found tool that failed to start is logged
    function notStarted(tool: string, without: string): void {
        if (Tools.available(tool))
            warnOnce(tool + "-start", `${tool} could not be started; ${without}`);
    }

    function writeFailed(d: var, code: int, err: string): void {
        if (code === -1) {
            if (d.kind === "ddc")
                notStarted("ddcutil", "no external monitors");
            else
                notStarted("brightnessctl", "can't set the built-in display's or the keyboard light's brightness");
            return;
        }
        if (d.kind === "ddc") {
            warnOnce("ddc-" + d.name, `setting ${d.label} (bus ${d.name}) failed: ${err || "exit " + code}`);
            return;
        }
        // logind's refusal (another session in the foreground) reads "Permission denied"
        warnOnce(d.kind + "-" + err, `setting ${d.name} with brightnessctl failed: ${err || "exit " + code}`);
    }

    // Unless a write runs or waits
    function readSysfs(d: var): void {
        if (!alive(d) || d.kind === "ddc" || d.job.running || d.pending >= 0 || d.wanted >= 0)
            return;
        d.view.reload();
        const v = parseInt(d.view.text(), 10);
        if (!isNaN(v) && v >= 0)
            d.raw = Math.min(v, d.max);
    }

    function refresh(): void {
        for (const d of sysDevices)
            readSysfs(d);
        for (const d of ddcDevices) {
            d.readWanted = true;
            kick(d);
        }
    }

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
        if (!live || !Settings.values.display.ddc || !Tools.available("ddcutil")) {
            dropDdc();
            return;
        }
        detectWanted = true;
        tryDetect();
    }

    function tryDetect(): void {
        if (!detectWanted || detect.busy || ddcDevices.some(d => d.job.running))
            return;
        detectWanted = false;
        detect.run();
    }

    function dropDdc(): void {
        const old = ddcDevices;
        ddcDevices = [];
        for (const d of old)
            d.destroy();
    }

    // Lines: "<backlight|leds> <type|-> <max> <current> <name>"; ddcci* backlights are DDC's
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
        // sort() is stable: equal types keep the folder order (firmware, platform, raw)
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

    // `ddcutil detect`, terse or normal: [{ bus, output, model }] of the displays that answer. A block
    // starts at "Display <n>"; any other unindented line (Invalid, Busy, Phantom, Removed) ends it.
    // Output: the DRM connector less "cardN-".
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
            notStarted("ddcutil", "no external monitors");
            return;
        }
        if (/not readable and writable|i2c_dev must be loaded|No \/dev\/i2c devices exist/.test(out + "\n" + err))
            warnOnce("i2c", "ddcutil can't reach the monitors (no access to /dev/i2c-*); on NixOS set hardware.i2c.enable = true (the myelin module does), switch and restart myelin (or reboot). External monitors have no slider meanwhile.");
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

    // Re-reads after the open animation, DDC one monitor at a time: each ddcutil start forks this (big)
    // process on the UI thread and would stutter the morph.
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

    readonly property bool ddcOn: Settings.values.display.ddc
    onDdcOnChanged: if (started)
        Qt.callLater(rescanDdc)

    onLiveChanged: {
        if (!live) {
            viewRefresh.stop();
            ddcStep.stop();
        }
        if (started)
            Qt.callLater(rescan);
    }

    // Waits a turn: created from a binding, `live` may not hold yet in onCompleted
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

    // Outside changes the watch misses
    Timer {
        interval: 1000
        repeat: true
        running: root.live && root.sysDevices.length > 0
        onTriggered: {
            for (const d of root.sysDevices)
                root.readSysfs(d);
        }
    }

    // Each backlight and keyboard light: type, max, current; names last (folder names)
    Job {
        id: scan

        command: ["sh", "-c", 'for d in "$1"/class/backlight/* "$1"/class/leds/*::kbd_backlight; do [ -r "$d/max_brightness" ] || continue; read -r max < "$d/max_brightness" || continue; case $d in */class/leds/*) k=leds f=brightness t=- ;; *) k=backlight f=actual_brightness t=raw; [ -r "$d/type" ] && read -r t < "$d/type" ;; esac; cur=0; [ -r "$d/$f" ] && read -r cur < "$d/$f"; printf "%s %s %s %s %s\\n" "$k" "$t" "$max" "$cur" "${d##*/}"; done', "sh", Paths.sysfs]
        onFinished: (code, out) => root.scanned(out)
    }

    Job {
        id: detect

        command: ["ddcutil", "--terse", "detect"]
        onFinished: (code, out, err) => {
            root.detected(code, out, err);
            if (root.detectWanted)
                root.tryDetect();
            for (const d of root.ddcDevices)
                root.kick(d);
        }
    }
}

pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.lib

// Material You colour schemes from matugen, for theme.source "wallpaper" (the wallpaper of the island's
// output) and "custom" (theme.accent), with theme.scheme and theme.contrast. One run gives the dark and
// the light scheme, so a style change runs nothing. A change of what a run takes runs matugen again
// 200 ms later (changes meanwhile make one run). matugen runs with the shell's own config
// (theme/matugen.toml: ~/.config/matugen and its cache stay untouched), --dry-run (it writes and sets
// nothing) and, for an image, --source-color-index 0 (else it asks which colour, and fails without a
// terminal). The last scheme is kept in <state>/theme/scheme.json: a start shows it at once, then runs
// matugen again. A failed run (also matugen missing, or a panic on an image it can't read) leaves no
// scheme, with one warning: Theme then shows GNOME's colours. Nothing runs and no file is made while
// theme.source is "gnome".
Singleton {
    id: root

    // The island's output name, set by Island.qml: the "wallpaper" source's image is its wallpaper
    property string outputName: ""

    // { inputs, dark, light } (dark, light: each role of `roles` as "#rrggbb") of the last run that
    // gave one, or the file's at start; null before, after a failed run and while there is nothing to
    // run
    property var scheme: null

    // The roles kept of a scheme: those Theme maps
    readonly property list<string> roles: ["surface", "surface_container", "surface_container_lowest", "on_surface", "on_surface_variant", "primary", "on_primary", "error", "on_error"]

    readonly property var theme: Settings.values.theme
    readonly property bool wanted: theme.source !== "gnome"
    // The "wallpaper" source's image, a local path; "" without one
    readonly property string image: theme.source === "wallpaper" ? Paths.local(Bus.wallpaperFor(outputName)) : ""
    // What a run takes: { source, seed (theme.accent or the image), scheme, contrast }; null with
    // nothing to run (the "gnome" source, no wallpaper)
    readonly property var inputs: theme.source === "custom" || image !== "" ? {
        source: theme.source,
        seed: theme.source === "custom" ? theme.accent : image,
        scheme: theme.scheme,
        contrast: theme.contrast
    } : null
    // The inputs of the last run started: the same again start none; null after nothing to run
    property var asked: null
    // The inputs of the run going on (or the last one)
    property var ran: null
    // Paths.prepare of the file runs
    property bool opening: false

    readonly property string dir: Paths.state + "/theme"
    readonly property string file: dir + "/scheme.json"

    onWantedChanged: open()
    // (Settings may not be there yet while this singleton is created)
    Component.onCompleted: Qt.callLater(open)
    onInputsChanged: if (cache.ready)
        settle.restart()

    // The kept scheme's file, the first time a Material source is on; reading it starts the first run
    function open(): void {
        if (!wanted || cache.path !== "" || opening)
            return;
        opening = true;
        Paths.prepare(dir, [file], code => {
            if (code !== 0)
                console.warn("theme: could not create", file);
            opening = false;
            cache.path = file;
        });
    }

    function same(a: var, b: var): bool {
        return JSON.stringify(a) === JSON.stringify(b);
    }

    // Each role of `roles` from a map of role -> value (`pick` gives the "#rrggbb"), or null when one
    // is missing or not a "#rrggbb"
    function rolesOf(map: var, pick: var): var {
        const out = {};
        for (const r of roles) {
            const v = map && typeof map === "object" ? pick(map[r]) : undefined;
            if (typeof v !== "string" || !/^#[0-9a-fA-F]{6}$/.test(v))
                return null;
            out[r] = v;
        }
        return out;
    }

    // matugen's JSON (--json hex: colors.<role>.dark.color and .light.color) as { dark, light }, or null
    function parse(text: string): var {
        let d;
        try {
            d = JSON.parse(text);
        } catch (e) {
            return null;
        }
        const dark = rolesOf(d?.colors, c => c?.dark?.color);
        const light = rolesOf(d?.colors, c => c?.light?.color);
        return dark && light ? {
            dark: dark,
            light: light
        } : null;
    }

    function command(i: var): list<string> {
        const head = i.source === "custom" ? ["matugen", "color", "hex", i.seed] : ["matugen", "image", i.seed, "--source-color-index", "0"];
        return head.concat(["--config", Quickshell.shellPath("theme/matugen.toml"), "--dry-run", "--json", "hex", "--type", i.scheme, `--contrast=${i.contrast}`, "--quiet"]);
    }

    // After the settle time: runs matugen for new inputs, unless a run goes on (its end starts the
    // next); nothing to run drops the scheme
    function apply(): void {
        if (inputs === null) {
            scheme = null;
            asked = null;
        } else if (!job.busy && !same(inputs, asked)) {
            start();
        }
    }

    function start(): void {
        asked = inputs;
        ran = inputs;
        job.command = command(ran);
        job.run();
    }

    // A run's end. Inputs changed meanwhile: its result is dropped and the next run starts (or the
    // settle timer starts it). -1: matugen could not be started (Tools warned at start).
    function done(code: int, out: string, err: string): void {
        if (!same(ran, inputs)) {
            if (inputs !== null && !settle.running)
                start();
            return;
        }
        const s = code === 0 ? parse(out) : null;
        if (s === null) {
            scheme = null;
            if (code !== -1)
                warn(code, err);
            return;
        }
        scheme = {
            inputs: ran,
            dark: s.dark,
            light: s.light
        };
        cache.save();
    }

    // One warning per failure: the exit code and stderr's first line that says something (without colour
    // codes, matugen's bare "Error:" and its lines' "0: " numbers)
    function warn(code: int, err: string): void {
        const line = err.replace(/\x1b\[[0-9;]*m/g, "").split("\n").map(l => l.trim().replace(/^[0-9]+: /, "")).find(l => l !== "" && l !== "Error:") ?? "";
        const why = code !== 0 ? `exit code ${code}${line !== "" ? ": " + line : ""}` : "no colour scheme in its output";
        Log.warnOnce("theme", `${ran.seed} ${why}`, `matugen failed for ${ran.seed} (${why}); using GNOME's colours`);
    }

    Timer {
        id: settle

        interval: 200
        onTriggered: root.apply()
    }

    Job {
        id: job

        onFinished: (code, out, err) => root.done(code, out, err)
    }

    StateFile {
        id: cache

        // Anything that isn't a kept scheme reads as none: the next run writes the file anew
        parse: text => {
            let d = null;
            try {
                d = JSON.parse(text);
            } catch (e) {}
            const dark = root.rolesOf(d?.dark, v => v);
            const light = root.rolesOf(d?.light, v => v);
            return dark && light && d.inputs && typeof d.inputs === "object" ? {
                inputs: d.inputs,
                dark: dark,
                light: light
            } : {};
        }
        serialize: () => JSON.stringify(root.scheme, null, 1) + "\n"
        loaded: value => {
            if (root.scheme === null && value.inputs !== undefined)
                root.scheme = value;
            settle.restart();
        }
    }
}

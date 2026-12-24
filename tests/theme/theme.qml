//@ pragma StateDir $BASE/myelin
// The theme suite's shell: THEME_PHASE "gnome" prints every Theme colour per case ("COLOUR <case> <name>
// <#rrrrggggbbbbaaaa>"); "material" and "cache" drive Matugen, "export" ThemeExport, over the fake matugen
// ($FAKEDIR); "sizes" steps island.scale and fonts.size and prints the row sizes ("SIZE <scale>/<font> ...").
import QtQuick
import Quickshell
import Quickshell.Io

import qs.ui.controls
import qs.services.bus
import qs.settings
import qs.theme
import qs.testlib

ShellRoot {
    id: root

    readonly property string phase: Quickshell.env("THEME_PHASE") ?? ""
    readonly property string fakeDir: Quickshell.env("FAKEDIR") ?? ""
    readonly property string stateDir: Quickshell.env("XDG_STATE_HOME") + "/myelin/theme"

    // The island's wallpaper for the output DP-1
    WallpaperSource {
        id: wall

        property string url: ""

        function urlFor(output: string): string {
            return output === "DP-1" ? url : "";
        }
    }

    // The export, as the shell has it
    ThemeExport {
        theme: Theme
    }

    // Switch knobs, on and off
    Switch {
        id: switchOn

        checked: true
    }

    Switch {
        id: switchOff
    }

    // A file's text at once ("" when missing)
    FileView {
        id: reader

        blockAllReads: true
        printErrors: false
    }

    Runner {
        id: t

        prefix: root.phase + ": "

        readonly property var modes: ["auto", "dark", "light"]
        readonly property var schemes: ["", "default", "prefer-dark", "prefer-light"]
        readonly property var accents: ["", "blue", "teal", "green", "yellow", "orange", "red", "pink", "purple", "slate", "magenta"]
        // GNOME's colours, dark and light (material: taken at its start)
        property var gnomeDark: null
        property var gnomeLight: null
        // A run() of the state folder's check
        property var stateSeen: null
        // The export's stamp before a run (stamped())
        property string stampBefore: ""
        // The fake's schemes, by name
        property var fixtures: ({})

        function readNow(path: string): string {
            reader.path = path;
            reader.reload();
            return reader.text();
        }

        function hex16(c: color): string {
            return "#" + [c.r, c.g, c.b, c.a].map(v => Math.round(v * 65535).toString(16).padStart(4, "0")).join("");
        }

        function colours(): var {
            const out = {};
            for (const k of Object.keys(Theme).sort()) {
                const v = Theme[k];
                if (v !== null && typeof v === "object" && v.hslLightness !== undefined && v.a !== undefined)
                    out[k] = hex16(v);
            }
            return out;
        }

        function printCase(label: string): void {
            const c = colours();
            for (const k of Object.keys(c))
                say(`COLOUR ${label} ${k} ${c[k]}`);
        }

        // Sets a key through the overrides, then waits for its value
        function set(key: string, value: var): var {
            const why = Settings.setOverride(key, value);
            if (why !== "")
                ok(`set ${key}`, false, why);
            return waitFor(() => JSON.stringify(Settings.valueAt(key)) === JSON.stringify(value), 5000, `${key} = ${JSON.stringify(value)}`);
        }

        // The cases of a mode: every GNOME color-scheme with the blue accent;
        // in auto every accent too, on GNOME's dark and light style
        function cases(mode: string): var {
            const out = [];
            for (const s of schemes)
                out.push([s, "blue"]);
            if (mode === "auto") {
                for (const a of accents) {
                    if (a !== "blue") {
                        out.push(["", a]);
                        out.push(["prefer-light", a]);
                    }
                }
            }
            return out;
        }

        function printMode(pass: string, mode: string): void {
            for (const [s, a] of cases(mode)) {
                GnomeTheme.colorScheme = s;
                GnomeTheme.accentColor = a;
                printCase(`${pass}${mode}/${s || "unset"}/${a || "unset"}`);
            }
            GnomeTheme.colorScheme = "";
            GnomeTheme.accentColor = "";
        }

        function gnomeSteps(): var {
            const steps = [() => waitFor(() => Settings.valueAt("theme.mode") === "auto", 5000, "the settings")];
            for (const pass of ["", "keys "]) {
                if (pass !== "")
                    steps.push(() => "contrast" in Settings.values.theme ? set("theme.contrast", 1) : null, () => "scheme" in Settings.values.theme ? set("theme.scheme", "scheme-vibrant") : null, () => "accent" in Settings.values.theme ? set("theme.accent", "#ff0000") : null);
                for (const mode of modes) {
                    steps.push(() => set("theme.mode", mode), () => {
                        if (pass === "" || "contrast" in Settings.values.theme)
                            printMode(pass, mode);
                    });
                }
            }
            steps.push(() => ok("printed", true));
            return steps;
        }

        function runs(): int {
            return Number(readNow(`${root.fakeDir}/matugen.plan.n`).trim() || "0");
        }

        function args(run: int): var {
            return readNow(`${root.fakeDir}/matugen.args.${run}`).split("\n").filter(l => l !== "");
        }

        // A fake's scheme for a style: each role's "#rrggbb" by name
        function fixture(name: string, mode: string): var {
            if (!(name in fixtures))
                fixtures[name] = JSON.parse(readNow(`${root.fakeDir}/${name}.json`)).colors;
            const out = {};
            for (const [k, v] of Object.entries(fixtures[name]))
                out[k] = v[mode].color;
            return out;
        }

        // The Theme colours a scheme's roles make in a style
        function picks(name: string, mode: string): var {
            const m = fixture(name, mode);
            const light = mode === "light";
            const h = (c, a) => hex16(Qt.alpha(c, a ?? 1));
            return {
                surfaceSolid: h(light ? m.surface_container_lowest : m.surface_container),
                ground: h(light ? m.surface_container : m.surface),
                ink: h(m.on_surface),
                inkDim: h(m.on_surface_variant),
                inkMuted: h(m.on_surface_variant, 0.85),
                selection: h(m.on_surface, 0.12),
                hover: h(m.on_surface, 0.06),
                hairline: h(m.on_surface, 0.08),
                accent: h(m.primary),
                accentInk: h(m.primary),
                inkOnAccent: h(m.on_primary),
                accentSoft: h(m.primary, 0.16),
                bad: h(m.error),
                badFill: h(m.error),
                inkOnBad: h(m.on_error)
            };
        }

        // Theme's colours of the names `want` has
        function some(want: var): var {
            const c = colours();
            const out = {};
            for (const k of Object.keys(want))
                out[k] = c[k];
            return out;
        }

        function shows(name: string, mode: string): bool {
            return JSON.stringify(some(picks(name, mode))) === JSON.stringify(picks(name, mode));
        }

        function common(type: string, contrast: string): var {
            return ["--config", Quickshell.shellPath("theme/matugen.toml"), "--dry-run", "--json", "hex", "--type", type, `--contrast=${contrast}`, "--quiet"];
        }

        function materialSteps(): var {
            return [() => waitFor(() => Settings.valueAt("theme.source") === "gnome", 5000, "the settings"), () => {
                    Bus.wallpaper = wall;
                    Matugen.outputName = "DP-1";
                    gnomeDark = colours();
                    GnomeTheme.colorScheme = "prefer-light";
                    gnomeLight = colours();
                    GnomeTheme.colorScheme = "";
                    return hold(600);
                }, () => {
                    stateSeen = run(`[ -e "${root.stateDir}" ] && echo there || echo none`);
                    return waitFor(() => stateSeen.done, 5000, "the state folder looked at");
                }, () => {
                    check("gnome: no state folder", stateSeen.out.trim(), "none");
                    check("gnome: a switch's knob white", [switchOn.indicator.children[0].color, switchOff.indicator.children[0].color].map(c => hex16(c)), [hex16("#ffffff"), hex16("#ffffff")]);
                    check("gnome: no run, no scheme", [runs(), Matugen.scheme], [0, null]);
                    return set("theme.source", "custom");
                }, () => waitFor(() => Matugen.scheme !== null, 5000, "the first scheme"), () => {
                    check("custom: the arguments", args(1), ["color", "hex", "#3584e4"].concat(common("scheme-tonal-spot", "0")));
                    check("custom: the roles (dark)", some(picks("scheme-a", "dark")), picks("scheme-a", "dark"));
                    check("custom: good and warn stay GNOME's", [Theme.good, Theme.warn].map(c => hex16(c)), [gnomeDark.good, gnomeDark.warn]);
                    check("custom: a switch's knob on the accent, white when off", [switchOn.indicator.children[0].color, switchOff.indicator.children[0].color].map(c => hex16(c)), [hex16(Theme.inkOnAccent), hex16("#ffffff")]);
                    check("custom: dotIdle and the overlays from the ink", [Theme.dotIdle, Theme.fill, Theme.track].map(c => hex16(c)), [0.36, 0.08, 0.12].map(a => hex16(Qt.alpha(Theme.ink, a))));
                    return waitFor(() => readNow(`${root.stateDir}/scheme.json`).includes("primary"), 3000, "the scheme kept");
                }, () => {
                    const kept = JSON.parse(readNow(`${root.stateDir}/scheme.json`) || "{}");
                    check("custom: the scheme kept", [kept.inputs, kept.dark?.primary, kept.light?.on_surface], [
                        {
                            source: "custom",
                            seed: "#3584e4",
                            scheme: "scheme-tonal-spot",
                            contrast: 0
                        },
                        fixture("scheme-a", "dark").primary, fixture("scheme-a", "light").on_surface]);
                    return set("theme.mode", "light");
                }, () => {
                    check("light: the roles", some(picks("scheme-a", "light")), picks("scheme-a", "light"));
                    return hold(600);
                }, () => {
                    check("light: no run for a style change", runs(), 1);
                    Settings.setOverride("theme.scheme", "scheme-vibrant");
                    return set("theme.contrast", 0.5);
                }, () => waitFor(() => runs() === 2, 5000, "the second run"), () => hold(800), () => {
                    check("scheme and contrast: one run, their arguments", [runs(), args(2)], [2, ["color", "hex", "#3584e4"].concat(common("scheme-vibrant", "0.5"))]);
                    wall.url = "file:///walls/wall%20one.png";
                    return set("theme.source", "wallpaper");
                }, () => waitFor(() => shows("scheme-b", "light"), 5000, "the wallpaper's scheme"), () => {
                    check("wallpaper: the arguments", args(3), ["image", "/walls/wall one.png", "--source-color-index", "0"].concat(common("scheme-vibrant", "0.5")));
                    wall.url = "file:///walls/missing.png";
                    return waitFor(() => Matugen.scheme === null, 5000, "exit 1's end");
                }, () => {
                    check("exit 1: GNOME's roles", colours(), gnomeLight);
                    check("exit 1: the image", args(4)[1], "/walls/missing.png");
                    wall.url = "";
                    return hold(800);
                }, () => {
                    check("no wallpaper: no run, GNOME's roles", [runs(), Matugen.scheme], [4, null]);
                    wall.url = "file:///walls/odd.avif";
                    return waitFor(() => runs() === 5, 5000, "the panic's run");
                }, () => hold(600), () => {
                    check("panic: GNOME's roles", [Matugen.scheme, colours()], [null, gnomeLight]);
                    return set("theme.source", "custom");
                }, () => waitFor(() => runs() === 6, 5000, "the run that says nothing"), () => hold(600), () => {
                    check("no scheme in the output: GNOME's roles", [Matugen.scheme, colours()], [null, gnomeLight]);
                    return set("theme.accent", "#9141ac");
                }, () => waitFor(() => shows("scheme-a", "light"), 5000, "a scheme again"), () => {
                    check("accent: its hex", args(7)[2], "#9141ac");
                    wall.url = "";
                    return set("theme.source", "wallpaper");
                }, () => waitFor(() => Matugen.scheme === null, 5000, "the scheme dropped"), () => {
                    check("wallpaper without one: GNOME's roles, no run", [colours(), runs()], [gnomeLight, 7]);
                    return set("theme.source", "custom");
                }, () => waitFor(() => shows("scheme-a", "light"), 5000, "custom's scheme again"), () => set("theme.source", "gnome"), () => {
                    check("gnome again: GNOME's roles at once", colours(), gnomeLight);
                    return hold(600);
                }, () => check("gnome again: no run", runs(), 8)];
        }

        function cacheSteps(): var {
            return [() => waitFor(() => Matugen.scheme !== null, 3000, "the kept scheme"), () => {
                    check("the kept scheme at once, before the run ends", [shows("scheme-b", "dark"), Matugen.scheme.inputs.seed], [true, "#3584e4"]);
                    return waitFor(() => runs() === 1, 3000, "the first run");
                }, () => set("theme.accent", "#9141ac"), () => waitFor(() => runs() === 2, 8000, "the run for the new accent"), () => {
                    check("an accent changed during a run: its result dropped", shows("scheme-b", "dark"), true);
                    return waitFor(() => shows("scheme-a", "dark"), 8000, "the run's scheme");
                }, () => {
                    check("then the run's: two runs, the second for the new accent", [runs(), args(2)[2]], [2, "#9141ac"]);
                    return waitFor(() => (JSON.parse(readNow(`${root.stateDir}/scheme.json`) || "{}").dark?.primary ?? "") === fixture("scheme-a", "dark").primary, 3000, "the run's scheme kept");
                }, () => ok("then the run's: kept", true)];
        }

        // The export's files: { colors (parsed), toml (text) }
        function exported(): var {
            const text = readNow(`${root.stateDir}/colors.json`);
            return {
                colors: text === "" ? null : JSON.parse(text),
                toml: readNow(`${root.stateDir}/matugen.toml`)
            };
        }

        // The targets the toml turns on, by their [templates.<id>] tables
        function enabled(toml: string): var {
            return toml.split("\n[templates.").slice(1).filter(b => b.includes("\nenabled = true")).map(b => b.split("]")[0]);
        }

        // Run n has written what it records (its $SHELL first, its arguments last)
        function ran(n: int): bool {
            return runs() >= n && args(n).length > 0;
        }

        // The stamp file holds a whole stamp (an md5 and a newline) other than `before`: a good run ended
        function stamped(path: string, before: string): bool {
            const now = readNow(path);
            return now.length === 33 && now !== before;
        }

        function exportSteps(): var {
            const files = [`${root.stateDir}/colors.json`, `${root.stateDir}/matugen.toml`];
            const stamp = `${root.stateDir}/export.stamp`;
            const exportArgs = ["json", files[0], "--config", files[1], "--quiet"];
            const hex = c => "#" + [c.r, c.g, c.b].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("");
            return [() => waitFor(() => Settings.valueAt("theme.source") === "gnome", 5000, "the settings"), () => hold(1200), () => {
                    stateSeen = run(`[ -e "${root.stateDir}" ] && echo there || echo none`);
                    return waitFor(() => stateSeen.done, 5000, "the state folder looked at");
                }, () => {
                    check("off: no state folder, no run", [stateSeen.out.trim(), runs()], ["none", 0]);
                    return set("theme.export.kitty", true);
                }, () => waitFor(() => ran(1), 5000, "the first run"), () => {
                    check("on: the arguments", args(1), exportArgs);
                    check("on: hooks under sh", readNow(`${root.fakeDir}/matugen.shell.1`).trim(), "sh");
                    const e = exported();
                    check("on: the style", [e.colors?.mode, e.colors?.is_dark_mode], ["dark", true]);
                    check("on: the roles, opaque", [e.colors?.myelin.accent.color, e.colors?.myelin.ground.color, e.colors?.myelin.border.color], [hex(Theme.accent), hex(Theme.ground), hex(Qt.tint(Theme.ground, Theme.hairline))]);
                    check("on: every role", Object.keys(e.colors?.myelin ?? {}).sort(), ["accent", "accentInk", "accentSoft", "bad", "badFill", "border", "good", "ground", "ink", "inkDim", "inkMuted", "inkOnAccent", "inkOnBad", "selection", "surface", "warn"]);
                    check("on: MD3 names as roles", [e.colors?.colors.primary.default.color, e.colors?.colors.on_surface.default.color, e.colors?.colors.surface_container.default.color], [hex(Theme.accent), hex(Theme.ink), hex(Theme.surfaceSolid)]);
                    check("on: only kitty's template", enabled(e.toml), ["kitty"]);
                    check("on: kitty's template, output and reload", ["input_path", "output_path", "post_hook"].map(k => e.toml.split("\n[templates.kitty]\n")[1]?.split("\n").find(l => l.startsWith(k + " = "))), [`input_path = "${Quickshell.shellPath("theme/export/kitty.template")}"`, `output_path = "${root.stateDir}/kitty.conf"`, `post_hook = "pkill -USR1 -x 'kitty|\\\\.kitty-wrapped'"`]);
                    stateSeen = run(`stat -c %a "${root.stateDir}" ${files.concat([stamp]).map(f => `"${f}"`).join(" ")}`);
                    return waitFor(() => stateSeen.done, 5000, "the modes");
                }, () => {
                    check("on: the folder 700, its files 600", stateSeen.out.trim().split("\n"), ["700", "600", "600", "600"]);
                    return set("theme.accent", "#ff0000");
                }, () => hold(1200), () => {
                    check("unchanged colours: no run", runs(), 1);
                    return set("theme.export.foot", true);
                }, () => waitFor(() => ran(2), 5000, "the run for foot"), () => {
                    check("a target on: in the toml, run", [enabled(exported().toml), args(2)], [["kitty", "foot"], exportArgs]);
                    return set("theme.mode", "light");
                }, () => waitFor(() => ran(3), 5000, "the run for the light style"), () => {
                    const e = exported();
                    check("light: the style and its roles", [e.colors?.mode, e.colors?.is_dark_mode, e.colors?.myelin.ground.color], ["light", false, hex(Theme.ground)]);
                    Settings.setOverride("theme.mode", "dark");
                    return set("theme.export.niri", true);
                }, () => waitFor(() => ran(4), 5000, "the burst's run"), () => hold(1200), () => {
                    check("a burst: one run", [runs(), enabled(exported().toml), exported().colors?.mode], [4, ["niri", "kitty", "foot"], "dark"]);
                    return set("theme.export.kitty", false);
                }, () => waitFor(() => ran(5), 5000, "the failing run"), () => hold(600), () => {
                    check("a target off: out of the toml", enabled(exported().toml), ["niri", "foot"]);
                    check("a failed run: not again for the same inputs", runs(), 5);
                    Settings.setOverride("theme.export.niri", false);
                    return set("theme.export.foot", false);
                }, () => hold(600), () => set("theme.mode", "light"), () => hold(1200), () => {
                    check("all off: no run, the files kept", [runs(), enabled(exported().toml), exported().colors?.mode], [5, ["niri", "foot"], "dark"]);
                    Settings.setOverride("theme.mode", "dark");
                    Settings.setOverride("theme.export.niri", true);
                    return set("theme.export.foot", true);
                }, () => waitFor(() => ran(6), 5000, "the run after the failed one"), () => hold(600), () => {
                    check("on again over files that match, no good run of them: one run", [runs(), enabled(exported().toml), readNow(stamp).length], [6, ["niri", "foot"], 33]);
                    Settings.setOverride("theme.export.niri", false);
                    return set("theme.export.foot", false);
                }, () => hold(600), () => {
                    stampBefore = readNow(stamp);
                    return set("theme.export.foot", true);
                }, () => waitFor(() => ran(7), 5000, "the run on again"), () => {
                    check("on again: the toml's change alone, run", enabled(exported().toml), ["foot"]);
                    // Off only once the run ended: a writer gone before its stamp is written counts the run as
                    // cut short, and the next one runs again
                    return waitFor(() => stamped(stamp, stampBefore), 5000, "the run's stamp");
                }, () => set("theme.export.foot", false), () => hold(600), () => set("theme.export.foot", true), () => hold(1200), () => {
                    check("on again over files that match a good run: no run", runs(), 7);
                    return set("theme.export.foot", false);
                }, () => hold(600), () => {
                    // In place, as a package update does
                    stateSeen = run(`f="${Quickshell.shellPath("theme/export/foot.template")}"; chmod u+w "$f" && echo "# edited" >> "$f"`);
                    return waitFor(() => stateSeen.done, 5000, "the template edited");
                }, () => set("theme.export.foot", true), () => waitFor(() => ran(8), 5000, "the run for the edited template"), () => hold(600), () => {
                    check("on again over files that match, a template changed: one run", runs(), 8);
                    return set("theme.export.niri", true);
                }, () => waitFor(() => ran(9), 5000, "niri's run"), () => hold(600), () => check("niri on: one run", [runs(), enabled(exported().toml)], [9, ["niri", "foot"]])];
        }

        // Each size around a lead or control is it plus twice a whole inset, at every scale and font size
        function sizesSteps(): var {
            const odd = [];
            const far = [];
            const steps = [() => waitFor(() => Settings.valueAt("theme.source") === "gnome", 5000, "the settings")];
            for (const f of [8, 11, 12, 13, 16, 24])
                for (let i = 0; i <= 14; i++) {
                    const s = Math.round(80 + 5 * i) / 100;
                    steps.push(() => set("fonts.size", f), () => set("island.scale", s), () => {
                        const at = `${s}/${f}`;
                        if (Theme.sizeScale !== s || Theme.unit !== f)
                            odd.push(`${at}: Theme at ${Theme.sizeScale}/${Theme.unit}`);
                        const insets = {
                            row: Theme.rowHeight - Theme.rowIconSize,
                            tall: Theme.rowHeightTall - Theme.rowHeight,
                            control: Theme.rowHeight - Theme.controlHeight,
                            switch: Theme.rowHeight - Theme.switchHeight,
                            form: Theme.formHeight - Theme.controlHeight
                        };
                        for (const [k, d] of Object.entries(insets))
                            if (d <= 0 || d % 2 !== 0)
                                odd.push(`${at} ${k}: ${d}`);
                        if (Math.abs(Theme.rowHeight - Theme.px(2.85 * f)) > 1 || Math.abs(Theme.rowHeightTall - Theme.px(3.85 * f)) > 1)
                            far.push(`${at}: ${Theme.rowHeight}, ${Theme.rowHeightTall}`);
                        if (f === 12)
                            console.log(`SIZE ${at} row ${Theme.rowHeight} tall ${Theme.rowHeightTall} inset ${Theme.rowInset} control ${Theme.controlHeight} switch ${Theme.switchHeight} form ${Theme.formHeight}`);
                    });
                }
            steps.push(() => {
                check("sizes: each is what it centres plus twice a whole inset", odd, []);
                check("sizes: rows within a pixel of 2.85 and 3.85 units", far, []);
            });
            return steps;
        }

        steps: root.phase === "gnome" ? gnomeSteps() : root.phase === "sizes" ? sizesSteps() : root.phase === "material" ? materialSteps() : root.phase === "cache" ? cacheSteps() : root.phase === "export" ? exportSteps() : [() => ok("THEME_PHASE known", false, root.phase)]
    }
}

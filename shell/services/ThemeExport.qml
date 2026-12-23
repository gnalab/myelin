pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

import qs.lib

import "../theme/export/Targets.js" as Targets

// The island's colours for the apps theme.export.* turns on; the writer exists only while one is on. It
// writes <state>/theme/colors.json (the current style's colours in matugen's json shape: the island's roles
// under `myelin`, some MD3 names under `colors`) and matugen.toml (a template of theme/export/ per target,
// the off ones disabled), then runs `matugen json` when either text differs from its file, so also when
// the files a run before left are out of date. matugen renders each target into <state>/theme/ and runs its
// post_hook (a reload signal) with SHELL=sh. A change runs it 500 ms later, once for a burst.
Scope {
    id: root

    // The Theme singleton (services don't import qs.theme)
    required property var theme

    LazyLoader {
        active: Object.values(Settings.values.theme.export).some(v => v === true)

        Writer {
            theme: root.theme
        }
    }

    component Writer: Scope {
        id: writer

        required property var theme

        readonly property var on: Settings.values.theme.export
        readonly property string dir: Paths.state + "/theme"
        readonly property string colorsPath: dir + "/colors.json"
        readonly property string configPath: dir + "/matugen.toml"

        // Each role as "#rrggbb", opaque: one with alpha over the ground, as on a panel
        readonly property var roles: {
            const t = theme;
            const g = t.ground;
            const out = {};
            for (const [name, c] of Object.entries({
                surface: t.surfaceSolid,
                ground: g,
                selection: t.selection,
                border: t.border,
                ink: t.ink,
                inkDim: t.inkDim,
                inkMuted: t.inkMuted,
                accent: t.accent,
                accentInk: t.accentInk,
                inkOnAccent: t.inkOnAccent,
                accentSoft: t.accentSoft,
                good: t.good,
                warn: t.warn,
                bad: t.bad,
                badFill: t.badFill,
                inkOnBad: t.inkOnBad
            }))
                out[name] = hex(c, g);
            return out;
        }
        // MD3 names other matugen templates read, each as one of the roles
        readonly property var md3: ({
                background: "ground",
                on_background: "ink",
                surface: "ground",
                on_surface: "ink",
                surface_container: "surface",
                on_surface_variant: "inkDim",
                outline: "inkMuted",
                outline_variant: "border",
                primary: "accent",
                on_primary: "inkOnAccent",
                primary_container: "accentSoft",
                source_color: "accent",
                error: "bad",
                on_error: "inkOnBad"
            })

        // A colour as matugen's templates read one: { color } (a bare string isn't a colour to them)
        readonly property string colorsText: {
            const mine = {};
            for (const [name, v] of Object.entries(roles))
                mine[name] = {
                    color: v
                };
            const colors = {};
            for (const [name, role] of Object.entries(md3))
                colors[name] = {
                    default: {
                        color: roles[role]
                    }
                };
            return JSON.stringify({
                mode: theme.light ? "light" : "dark",
                is_dark_mode: !theme.light,
                myelin: mine,
                colors: colors
            }, null, 1) + "\n";
        }
        readonly property string configText: {
            const lines = ["# The theme export's matugen config (theme.export.*), written anew on every change", "[config]"];
            for (const t of Targets.all) {
                lines.push("", `[templates.${t.id}]`, `input_path = ${tomlString(Quickshell.shellPath(`theme/export/${t.id}.template`))}`, `output_path = ${tomlString(dir + "/" + t.file)}`, `enabled = ${on[t.id] === true}`);
                if (t.hook !== "")
                    lines.push(`post_hook = ${tomlString(t.hook)}`);
            }
            return lines.join("\n") + "\n";
        }

        // Both files read
        property bool ready: false
        property bool writing: false
        // A file was written since the last run
        property bool changed: false

        // "#rrggbb" of `c` over the opaque `under`
        function hex(c: color, under: color): string {
            const mix = (v, u) => Math.round((v * c.a + u * (1 - c.a)) * 255).toString(16).padStart(2, "0");
            return "#" + mix(c.r, under.r) + mix(c.g, under.g) + mix(c.b, under.b);
        }

        // A TOML basic string: JSON's escapes are TOML's, DEL aside
        function tomlString(s: string): string {
            return JSON.stringify(s).replace(/\x7f/g, "\\u007f");
        }

        // One write at a time, the config first; a run once both match; a write's or the run's end calls it
        // again
        function sync(): void {
            if (!ready || writing || job.busy)
                return;
            if (config.text() !== configText) {
                write(config, configText);
            } else if (colors.text() !== colorsText) {
                write(colors, colorsText);
            } else if (changed) {
                changed = false;
                job.run();
            }
        }

        function write(view: FileView, text: string): void {
            writing = true;
            changed = true;
            view.setText(text);
        }

        function saveFailed(path: string, error: int): void {
            writing = false;
            Log.warnOnce("theme export", path, `could not write ${path} (${FileViewError.toString(error)})`);
        }

        // -1: matugen could not start (Tools warned at start)
        function finished(code: int, err: string): void {
            if (code > 0) {
                const line = err.replace(/\x1b\[[0-9;]*m/g, "").split("\n").map(l => l.replace(/^\s*(Error:)?\s*/, "").trim()).find(l => l !== "") ?? "";
                Log.warnOnce("theme export", `${code} ${line}`, `matugen failed (exit code ${code}${line !== "" ? ": " + line : ""})`);
            }
            sync();
        }

        onColorsTextChanged: settle.restart()
        onConfigTextChanged: settle.restart()
        // Settings may not be there yet while it is created
        Component.onCompleted: Qt.callLater(() => Paths.prepare(dir, [colorsPath, configPath], code => {
                if (code !== 0) {
                    console.warn("theme export: could not create", dir);
                    return;
                }
                colors.path = colorsPath;
                config.path = configPath;
                ready = true;
                settle.restart();
            }))

        Timer {
            id: settle

            interval: 500
            onTriggered: writer.sync()
        }

        // Read once (blocking: the text is there when `ready` is set), then written only here
        FileView {
            id: colors

            watchChanges: false
            printErrors: false
            blockLoading: true
            onSaved: {
                writer.writing = false;
                writer.sync();
            }
            onSaveFailed: error => writer.saveFailed(path, error)
        }

        FileView {
            id: config

            watchChanges: false
            printErrors: false
            blockLoading: true
            onSaved: {
                writer.writing = false;
                writer.sync();
            }
            onSaveFailed: error => writer.saveFailed(path, error)
        }

        // SHELL: matugen runs a post_hook with $SHELL -c (the user's may not be a POSIX shell)
        Job {
            id: job

            command: ["matugen", "json", writer.colorsPath, "--config", writer.configPath, "--quiet"]
            environment: ({
                    SHELL: "sh"
                })
            onFinished: (code, out, err) => writer.finished(code, err)
        }
    }
}

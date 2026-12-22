pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// Starts apps, commands and links. Each runs in its own systemd scope under
// app.slice (app-myelin-<id>-<random>.scope), so restarting or crashing the
// shell doesn't take it down; without systemd-run, a plain child with a
// warning. It gets the environment the shell started with: the variables the
// launcher (packaging/myelin.in) and quickshell's wrapper changed are put
// back from MYELIN_ORIG_<name>, and QS_CONFIG_PATH is removed (a Quickshell
// app would load myelin). A `watch` launch runs under an `sh` watcher that
// reports a non-zero exit within 2 s (`failed`). Every launch is logged with
// its command line unless `keep` is false.
Singleton {
    id: root

    readonly property list<string> wrapped: ["QT_PLUGIN_PATH", "NIXPKGS_QT6_QML_IMPORT_PATH", "QML_IMPORT_PATH", "XDG_DATA_DIRS", "PATH", "FONTCONFIG_FILE"]

    // Until Tools' look-up ran, systemd-run is assumed and systemd-cat left out
    readonly property string systemdRun: Tools.checked ? Tools.path("systemd-run") : "systemd-run"
    readonly property string systemdCat: Tools.path("systemd-cat")
    readonly property string envTool: Tools.path("env") || "env"
    readonly property string sleepTool: Tools.path("sleep") || "sleep"
    property bool warnedNoScope: false

    readonly property int watchMs: 2000

    // `kind`: the launch's `watch` ("app" couldn't start, "command" exited `code`)
    signal failed(name: string, icon: string, code: int, kind: string, keep: bool)

    readonly property string home: Quickshell.env("HOME") ?? "/"

    // `command`: program and arguments. `opts`: id (desktop id, for the scope),
    // name, workingDirectory ($HOME), terminal (a command line to run it in),
    // journal (output via systemd-cat), watch ("app"/"command") with icon, keep
    // (false: the line stays out of the log, which names only `name` and `why`;
    // the name goes to the journal as the scope's description, so it must not
    // hold the line either)
    function run(command: var, opts: var): void {
        const o = opts ?? {};
        const argv = buildCommand(Array.from(command), o);
        if (argv.length === 0)
            return;
        console.info("launch:", o.keep === false ? `${o.name ?? ""} (not logged: ${o.why ?? "typed with a leading space"})` : JSON.stringify(argv));
        if (!o.watch) {
            Quickshell.execDetached({
                command: argv,
                workingDirectory: o.workingDirectory || home,
                environment: environment()
            });
            return;
        }
        watcher.createObject(root, {
            command: ["sh", "-c", watchScript, "sh", envTool, sleepTool, String(Math.ceil(watchMs / 100))].concat(argv),
            workingDirectory: o.workingDirectory || home,
            environment: environment(),
            name: o.name ?? "",
            icon: o.icon ?? "",
            kind: o.watch,
            keep: o.keep !== false,
            running: true
        });
    }

    // $1 env, $2 sleep, $3 polls of 100 ms, then the command line. A background
    // job of a non-interactive sh ignores SIGINT and SIGQUIT; env restores them.
    readonly property string watchScript: 'e=$1; s=$2; n=$3; shift 3; "$e" --default-signal=INT,QUIT "$@" </dev/null >/dev/null 2>&1 & pid=$!; while [ "$n" -gt 0 ]; do "$s" 0.1; if ! kill -0 "$pid" 2>/dev/null; then wait "$pid"; exit $?; fi; n=$((n - 1)); done; exit 0'

    Component {
        id: watcher

        Process {
            id: watch

            property string name
            property string icon
            property string kind
            property bool keep

            onExited: code => {
                if (code !== 0) {
                    console.warn(`launch: ${watch.name} ended within ${root.watchMs} ms with status ${code}`);
                    root.failed(watch.name, watch.icon, code, watch.kind, watch.keep);
                }
                watch.destroy();
            }
        }
    }

    function buildCommand(command: var, o: var): var {
        if (command.length === 0)
            return [];
        const argv = o.terminal ? Array.from(o.terminal).concat(command) : o.journal && systemdCat !== "" ? [systemdCat, "-t", "myelin-run"].concat(command) : command;
        if (systemdRun === "") {
            if (!warnedNoScope)
                console.warn("launch: systemd-run not found; apps start as the shell's children and end with it");
            warnedNoScope = true;
            return argv;
        }
        const unit = `app-myelin-${escapeUnit(o.id || "run")}-${randomSuffix()}.scope`;
        const scope = [systemdRun, "--user", "--scope", "--quiet", "--collect", "--expand-environment=no", "--slice=app.slice"];
        // systemd refuses a unit name over 255 characters: let it pick one
        if (unit.length <= 255)
            scope.push(`--unit=${unit}`);
        if (o.name)
            scope.push(`--description=${o.name}`);
        return scope.concat(["--"], argv);
    }

    // null unsets
    function environment(): var {
        const env = {
            QS_CONFIG_PATH: null,
            MYELIN_ORIG: null
        };
        const saved = Quickshell.env("MYELIN_ORIG") !== null;
        for (const name of wrapped) {
            if (saved)
                env[name] = Quickshell.env("MYELIN_ORIG_" + name);
            env["MYELIN_ORIG_" + name] = null;
        }
        return env;
    }

    // systemd.unit(5) escaping: [A-Za-z0-9:_.] stay, "/" becomes "-", other bytes
    // (and a leading ".") \xNN of their UTF-8
    function escapeUnit(s: string): string {
        let out = "";
        for (const ch of s) {
            const code = ch.codePointAt(0);
            if (/[A-Za-z0-9:_.]/.test(ch))
                out += ch;
            else if (ch === "/")
                out += "-";
            else if (code < 0x80)
                out += "\\x" + code.toString(16).padStart(2, "0");
            else
                out += utf8Escaped(ch);
        }
        return out.startsWith(".") ? "\\x2e" + out.substring(1) : out;
    }

    function utf8Escaped(ch: string): string {
        try {
            return encodeURIComponent(ch).replace(/%([0-9A-F]{2})/g, (m, hex) => "\\x" + hex.toLowerCase());
        } catch (e) {
            return "\\x3f";
        }
    }

    function randomSuffix(): string {
        return Date.now().toString(36) + Math.floor(Math.random() * 0x100000).toString(36);
    }
}

//@ pragma StateDir $BASE/myelin
// tests/core "tools" phase: the start-up tool check (services/Tools.qml) and
// the services reading it, without cava or systemd on PATH; a command run
// inside Apps.terminalFor's argv: sh expands the terminal part, the command's
// words stay as they are. test.sh fills in one import per module of the copy.
import QtQuick
import Quickshell

import qs.services
import qs.testlib

//MODULEIMPORTS//

ShellRoot {
    id: root

    // Read at creation: the services' values from the look-up, no fallbacks
    property var first: ({})
    // t.run's handle of the terminalFor run
    property var inTerminal: null

    Component.onCompleted: first = {
        cava: Tools.available("cava"),
        systemdRun: Launch.systemdRun,
        qalc: Calculator.qalcUsable,
        nmcli: Network.nmcliAvailable
    }

    Runner {
        id: t

        prefix: "tools: "
        steps: [() => {
                t.ok("cava missing", !Tools.available("cava"));
                t.ok("wtype found", Tools.available("wtype"));
                t.ok("wtype's path is absolute", Tools.path("wtype").startsWith("/") && Tools.path("wtype").endsWith("/wtype"), Tools.path("wtype"));
                t.check("no path for cava", Tools.path("cava"), "");
                t.ok("a command the table doesn't list is missing", !Tools.available("no-such-tool"));
                t.ok("both wl-clipboard commands found", Tools.available("wl-copy") && Tools.available("wl-paste"));
                t.ok("the commands are the table's", Tools.commands.includes("cava") && Tools.commands.includes("systemd-cat") && !Tools.commands.includes("notify-send"));
                t.check("at creation the services see the look-up", root.first, {
                    cava: false,
                    systemdRun: "",
                    qalc: true,
                    nmcli: true
                });
                t.ok("no systemd-run or systemd-cat found", Launch.systemdRun === "" && Launch.systemdCat === "");
                t.ok("the watcher's env and sleep absolute", Launch.envTool.startsWith("/") && Launch.envTool.endsWith("/env") && Launch.sleepTool.startsWith("/") && Launch.sleepTool.endsWith("/sleep"), Launch.envTool + " " + Launch.sleepTool);
                t.ok("qalc usable", Calculator.qalcUsable);
                t.ok("nmcli joins", Network.nmcliAvailable);
                const argv = Apps.terminalFor('printf "%s|" "$HOME" ~').concat(["a b", "$HOME", "*", "'"]);
                root.inTerminal = t.run(argv.map(a => "'" + a.replace(/'/g, "'\\''") + "'").join(" "));
                return t.waitFor(() => root.inTerminal.done, 5000, "the command in the terminal argv");
            }, () => {
                const home = Quickshell.env("HOME");
                t.check("terminalFor: sh reads the terminal, the command stays as it is", root.inTerminal.out, `${home}|${home}|a b|$HOME|*|'|`);
            }]
    }
}

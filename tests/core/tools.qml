//@ pragma StateDir $BASE/myelin
// The start-up tool check (services/Tools.qml) and the services reading it
// (Launch, the launcher's Calculator, the network's Network), run with a
// PATH that has wtype, qalc, coreutils and a fake nmcli but not cava or
// systemd (test.sh). The module imports are test.sh's (one per module of
// the copy).
import QtQuick
import Quickshell

import qs.services
import qs.testlib
//MODULEIMPORTS//

ShellRoot {
    id: root

    // Read before the look-up finished: available() is optimistic, the
    // services keep their fallbacks
    readonly property bool early: Tools.available("cava")
    readonly property bool earlyChecked: Tools.checked
    property var before: ({})

    Component.onCompleted: before = {
        checked: Tools.checked,
        systemdRun: Launch.systemdRun,
        systemdCat: Launch.systemdCat,
        envTool: Launch.envTool,
        sleepTool: Launch.sleepTool,
        qalc: Calculator.qalcUsable,
        nmcli: Network.nmcliAvailable
    }

    Runner {
        id: t

        prefix: "tools: "
        steps: [() => t.waitFor(() => Tools.checked, 10000, "the look-up"), () => {
                t.ok("before the look-up a command counts as there", root.earlyChecked || root.early);
                t.ok("cava missing", !Tools.available("cava"));
                t.ok("wtype found", Tools.available("wtype"));
                t.ok("wtype's path is absolute", Tools.path("wtype").startsWith("/") && Tools.path("wtype").endsWith("/wtype"), Tools.path("wtype"));
                t.check("no path for cava", Tools.path("cava"), "");
                t.ok("a command the table doesn't list is missing", !Tools.available("no-such-tool"));
                t.ok("both wl-clipboard commands found", Tools.available("wl-copy") && Tools.available("wl-paste"));
                t.ok("the commands are the table's", Tools.commands.includes("cava") && Tools.commands.includes("systemd-cat") && !Tools.commands.includes("notify-send"));
                const b = root.before;
                t.ok("the services were read before the look-up", !b.checked);
                t.ok("before: systemd-run by name, no systemd-cat", b.systemdRun === "systemd-run" && b.systemdCat === "", JSON.stringify(b));
                t.ok("before: the watcher's env and sleep by name", b.envTool === "env" && b.sleepTool === "sleep", JSON.stringify(b));
                t.ok("before: no qalc, no nmcli joins", !b.qalc && !b.nmcli, JSON.stringify(b));
                t.ok("after: no systemd-run or systemd-cat found", Launch.systemdRun === "" && Launch.systemdCat === "");
                t.ok("after: the watcher's env and sleep absolute", Launch.envTool.startsWith("/") && Launch.envTool.endsWith("/env") && Launch.sleepTool.startsWith("/") && Launch.sleepTool.endsWith("/sleep"), Launch.envTool + " " + Launch.sleepTool);
                t.ok("after: qalc usable", Calculator.qalcUsable);
                t.ok("after: nmcli joins", Network.nmcliAvailable);
            }]
    }
}

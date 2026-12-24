//@ pragma StateDir $BASE/myelin
// The real ThemeExport over the package's matugen, every theme.export.* on (settings.json): waits until
// matugen has rendered every target into <state>/theme/ (test.sh checks the files) and run the hooks.
import QtQuick
import Quickshell

import qs.settings
import qs.theme
import qs.testlib

import "theme/export/Targets.js" as Targets

ShellRoot {
    id: root

    readonly property string dir: Quickshell.env("XDG_STATE_HOME") + "/myelin/theme"

    ThemeExport {
        theme: Theme
    }

    Runner {
        id: t

        prefix: "export: "

        property var seen: null

        steps: [() => t.waitFor(() => Object.values(Settings.values.theme.export).every(v => v === true), 5000, "every target on"), () => t.hold(500), () => {
                // Every output there, then the hooks' log
                const files = Targets.all.map(x => `"${root.dir}/${x.file}"`).join(" ");
                const until = `for i in $(seq 200); do ok=1; for f in ${files}; do [ -s "$f" ] || ok=; done; [ -n "$ok" ] && [ "$(wc -l < "$FAKEDIR/pkill.args" 2> /dev/null)" -ge 6 ] && exit 0; sleep 0.1; done; exit 1`;
                t.seen = t.run(until);
                return t.waitFor(() => t.seen.done, 30000, "matugen's outputs");
            }, () => t.check("every target rendered, the hooks run", t.seen.code, 0)]
    }
}

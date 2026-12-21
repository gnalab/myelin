import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// The services suite's driver: runs the timeline $TIMELINE (JSON [[ms, action], ...])
// against the real Spectrum or GnomeTheme ($SVC) and logs "EV <text>".
ShellRoot {
    id: root

    readonly property string svc: Quickshell.env("SVC")
    readonly property var timeline: JSON.parse(Quickshell.env("TIMELINE"))
    property real t0: 0
    property int next: 0

    function ev(text) {
        console.log("EV " + text);
    }

    function sh(cmd) {
        helper.command = ["sh", "-c", cmd];
        helper.running = true;
    }

    function act(a) {
        ev("act " + a);
        const w = a.split(" ");
        if (w[0] === "want")
            Spectrum.wanted = w[1] === "1";
        else if (w[0] === "rewant") {
            Spectrum.wanted = false;
            Spectrum.wanted = true;
        } else if (w[0] === "theme")
            Settings.values = {
                theme: {
                    source: w[1]
                }
            };
        else if (w[0] === "toggle") {
            Settings.values = {
                theme: {
                    source: "x"
                }
            };
            Settings.values = {
                theme: {
                    source: "gnome"
                }
            };
        } else if (w[0] === "rm")
            sh("rm -f \"$FB/" + w[1] + "\"");
        else if (w[0] === "kill")
            sh("kill $(cat \"$FAKEDIR/" + w[1] + ".plan.pid\")");
        else if (w[0] === "end")
            Qt.quit();
    }

    Component.onCompleted: {
        t0 = Date.now();
        ev("t0 " + t0);
        tick.running = true;
    }

    Process {
        id: helper
    }

    Timer {
        id: tick
        interval: 20
        repeat: true
        onTriggered: {
            const now = Date.now() - root.t0;
            while (root.next < root.timeline.length && root.timeline[root.next][0] <= now)
                root.act(root.timeline[root.next++][1]);
        }
    }

    Connections {
        target: root.svc === "spectrum" ? Spectrum : null
        function onBarsChanged() {
            root.ev("bars " + (Spectrum.bars.length ? Spectrum.bars.map(v => v.toFixed(2)).join(",") : "-"));
        }
    }

    Connections {
        target: root.svc === "gnome" ? GnomeTheme : null
        function onColorSchemeChanged() {
            root.ev("scheme " + (GnomeTheme.colorScheme || "-"));
        }
        function onAccentColorChanged() {
            root.ev("accent " + (GnomeTheme.accentColor || "-"));
        }
    }
}

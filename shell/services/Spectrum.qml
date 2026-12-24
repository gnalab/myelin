pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import qs.lib

// Spectrum of the default output from cava (services/cava.conf), only while something sets `wanted`.
// PipeWire's peak levels can't do this: mastered music is peak-limited, so its peaks stay flat.
Singleton {
    id: root

    property bool wanted: false
    // 0..1 per band: left half the left channel, low frequencies in the centre. On a log curve, so a quiet
    // voice still lights a dot (cava's scale is fixed). Empty while nothing plays or cava doesn't run.
    property list<real> bars: []

    // ascii_max_range in cava.conf
    readonly property int range: 100
    // A band at 1% of the range shows at about 15% height, 10% at about 52%, 50% at about 85%
    readonly property real boost: 100

    function curve(v: real): real {
        return Math.log(1 + boost * Math.min(1, v / range)) / Math.log(1 + boost);
    }

    function parse(line: string): void {
        // stdout also carries cava's terminal title and notes about its shader files
        if (!/^(\d+;)+$/.test(line))
            return;
        bars = line.slice(0, -1).split(";").map(v => curve(Number(v)));
        silence.restart();
    }

    function clear(): void {
        silence.stop();
        if (bars.length > 0)
            bars = [];
    }

    // Restarted once, 2 s after it ended or failed to start (PipeWire restarting), each time it is wanted
    Supervised {
        id: cava

        command: ["cava", "-p", Quickshell.shellPath("services/cava.conf")]
        // cava writes shader and theme files into $XDG_CONFIG_HOME/cava even with -p: keep them out
        environment: ({
                XDG_CONFIG_HOME: Quickshell.cacheDir
            })
        wanted: root.wanted
        backoff: [2000]
        retries: 1
        retryFailedStart: true

        onLine: text => root.parse(text)
        onEnded: root.clear()
        onGaveUp: console.warn(`spectrum: cava stopped, the synth stays hidden${cava.lastError ? ": " + cava.lastError : ""}`)
    }

    // No frame for a while (cava sleeps after 1 s of silence, or stalls): no bars
    Timer {
        id: silence
        interval: 1000
        onTriggered: root.clear()
    }
}

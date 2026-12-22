//@ pragma StateDir $BASE/myelin
// The idle dim (lock/IdleDim.qml, a DimWindow per screen) and the countdown
// peek (island/IdleCountdown.qml) over an Idle copy whose dim stage is
// `testIdle` (test.sh), set here. The dim: a window per screen at once, the
// shade fades in to idle.dimOpacity (a value on the way, not a jump), lifts
// on input (the window kept until the lift has run, then gone, well before
// the dim's own duration), turns back from where it is when dimmed again
// during the lift. The countdown: a status peek "Locking in 20 s" that
// lives past peek.hold.status, counts down in place, ends with the dim; its
// hole is the island's hit area, on the main screen's window only.
import QtQuick
import Quickshell

import qs.island
import qs.lock
import qs.registry
import qs.services
import qs.testlib
import qs.theme

ShellRoot {
    id: root

    IdleDim {
        id: dim

        mainOutput: Quickshell.screens[0]?.name ?? ""
        hole: countdown.hole
    }

    IdleCountdown {
        id: countdown
    }

    readonly property real peak: Settings.values.idle.dimOpacity
    // The shade's opacity of the first window, sampled every 10 ms while
    // there is one (the last value before it went)
    property real lastShade: -1
    property real liftAt: 0
    property real goneAt: 0
    property real mid: 0
    property int slot0: -1
    property int seconds0: -1

    function wins(): var {
        return dim.testInstances;
    }
    // The first window's DimShade (the item with a `hole`)
    function shadeItem(): var {
        const w = wins()[0];
        return w ? t.find(w.contentItem, it => it.hole !== undefined) : null;
    }
    function shade(): real {
        const s = shadeItem();
        return s ? s.opacity : -1;
    }
    function peek(): var {
        return {
            mode: IslandState.mode,
            kind: IslandState.peekKind,
            data: IslandState.peekData,
            slot: IslandState.peekSlot,
            hole: countdown.hole
        };
    }

    Timer {
        interval: 10
        repeat: true
        running: true
        onTriggered: {
            if (root.wins().length > 0) {
                root.lastShade = root.shade();
            } else if (root.liftAt > 0 && root.goneAt === 0) {
                root.goneAt = Date.now();
            }
        }
    }

    Runner {
        id: t

        prefix: "idle: "
        steps: [
            () => {
                t.ok("no window at the start", root.wins().length === 0, root.wins().length);
                Idle.testIdle = true;
                t.ok("dimmed: a window per screen at once", root.wins().length === Quickshell.screens.length && root.wins().length > 0, root.wins().length);
                return t.waitFor(() => root.shade() > 0.05 && root.shade() < root.peak - 0.05, 3000, "the shade on its way");
            },
            () => t.waitFor(() => Math.abs(root.shade() - root.peak) < 0.01, 5000, "the shade at idle.dimOpacity"),
            // The lift: the window stays for it, then goes, well before
            // the dim's own duration would have passed
            () => {
                t.ok("dimmed: at idle.dimOpacity", Math.abs(root.shade() - root.peak) < 0.01, root.shade());
                root.goneAt = 0;
                root.liftAt = Date.now();
                Idle.testIdle = false;
                t.ok("lift: the window kept", root.wins().length > 0, root.wins().length);
                return t.waitFor(() => root.wins().length === 0, 5000, "the windows' end");
            },
            () => t.waitFor(() => root.goneAt > 0, 1000, "the sampler"),
            () => {
                const took = root.goneAt - root.liftAt;
                t.ok("lift: gone after the lift's time, before the dim's", took >= Theme.idleLiftDuration - 20 && took < (Theme.idleLiftDuration + Theme.idleDimDuration) / 2, [took, Theme.idleLiftDuration, Theme.idleDimDuration]);
                t.ok("lift: the shade (nearly) out when the window went", root.lastShade >= 0 && root.lastShade < root.peak * 0.3, root.lastShade);
                root.liftAt = 0;
                Idle.testIdle = true;
                return t.waitFor(() => Math.abs(root.shade() - root.peak) < 0.01, 5000, "the shade at idle.dimOpacity");
            },
            // Dimmed again during the lift: the same window, back up from
            // where the shade was
            () => {
                Idle.testIdle = false;
                return t.waitFor(() => root.shade() >= 0 && root.shade() < root.peak - 0.1, 3000, "the lift under way");
            },
            () => {
                Idle.testIdle = true;
                root.mid = root.shade();
                t.ok("dimmed during the lift: the window kept", root.wins().length > 0, root.wins().length);
                return t.waitFor(() => root.shade() > root.mid + 0.02, 3000, "the shade going back up");
            },
            () => t.hold(Theme.idleLiftDuration + 300),
            () => t.ok("dimmed during the lift: the window still there after the lift's time", root.wins().length > 0, root.wins().length),
            () => t.waitFor(() => Math.abs(root.shade() - root.peak) < 0.01, 5000, "the shade at idle.dimOpacity"),
            () => {
                Idle.testIdle = false;
                return t.waitFor(() => root.wins().length === 0, 5000, "the windows' end");
            },
            // The countdown: lock 30 s, dim 20 s before it; a status peek
            // time under the one-second tick
            () => {
                Settings.load(JSON.stringify({
                    idle: {
                        lock: 30,
                        dim: 20
                    },
                    peek: {
                        hold: {
                            status: 500
                        }
                    }
                }));
                IslandState.hitRect = Qt.rect(20, 0, 50, 30);
                t.ok("no peek, no hole before the dim", IslandState.mode !== "peek" && countdown.hole.width === 0, root.peek());
                Idle.testIdle = true;
                return t.waitFor(() => IslandState.mode === "peek" && IslandState.peekKind === "idle", 3000, "the countdown peek");
            },
            () => {
                root.slot0 = IslandState.peekSlot;
                root.seconds0 = IslandState.peekData.seconds ?? -1;
                t.ok("countdown: Locking in 20 s", root.seconds0 === 20 && PeekKinds.look("idle", IslandState.peekData).text === "Locking in 20 s", root.peek());
                t.ok("countdown: the hole is the island's hit area", countdown.hole.x === 20 && countdown.hole.y === 0 && countdown.hole.width === 50 && countdown.hole.height === 30, root.peek());
                const w = root.wins()[0];
                t.ok("countdown: the main screen's window leaves the hole out", w && w.hole.x === 20 && w.hole.width === 50, w ? [w.hole.x, w.hole.width] : null);
                return t.hold(700);
            },
            () => t.ok("countdown: still up after peek.hold.status", IslandState.mode === "peek" && IslandState.peekKind === "idle", root.peek()),
            () => t.waitFor(() => (IslandState.peekData.seconds ?? -1) === root.seconds0 - 1, 3000, "the next second"),
            () => {
                t.ok("countdown: a second later, in place (no swap)", IslandState.mode === "peek" && IslandState.peekKind === "idle" && IslandState.peekSlot === root.slot0, root.peek());
                Idle.testIdle = false;
                return t.waitFor(() => IslandState.mode !== "peek", 3000, "the peek's end");
            },
            () => t.ok("lift: the countdown peek ends, no hole", countdown.hole.width === 0, root.peek())
        ]
    }
}

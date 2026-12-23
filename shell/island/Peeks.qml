pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.registry
import qs.services

// The peek rules: which event peeks, and when. Events come in through level(), status() and pickLater();
// sources (PeekSource) keep what they have waiting. One peek at a time:
// - a level peek (a key) shows at once over any peek and never waits: one that can't show is dropped;
// - a status peek (a switch) never waits: it replaces a level, status or lower-ranked peek, and is dropped
//   over a higher-ranked one;
// - a source's peek waits behind a level peek and higher ranks; the source ranked first takes its turn.
Singleton {
    id: root

    // Lower goes first. A critical notification ranks above a level key, but a key just pressed still shows
    // over it (it comes back after). A prompt (a request awaiting an answer) goes before a critical one.
    readonly property var priorities: ({
            level: 0,
            prompt: 1,
            critical: 2,
            status: 3,
            normal: 4,
            low: 5
        })

    // A new list on every change, never changed in place
    property var sources: []
    // One waits for the user: a pinned island stays open
    readonly property bool holdsIsland: sources.some(s => s.holdsIsland)

    // What may peek over a fullscreen window, by peek.fullscreen; others wait (notifications, a source's
    // peek) or are dropped (level, status). A low notification never does; class "always" always does.
    readonly property var fullscreenKinds: ({
            quiet: ["level", "critical"],
            all: ["level", "critical", "normal", "status"],
            none: []
        })

    readonly property bool open: IslandState.rank(IslandState.mode) >= 2

    // The fullscreen rule: `kind` is a class of fullscreenKinds, or "always"
    function allowed(kind: string): bool {
        return kind === "always" || !IslandState.fullscreenWindow || fullscreenKinds[Settings.values.peek.fullscreen].includes(kind);
    }

    // `data`: what its PeekSpec.present reads. Shows for peek.hold.level; refused over an open state.
    function level(kind: string, data: var): void {
        if (Settings.values.peek.level && allowed(PeekKinds.byKind(kind)?.fullscreen ?? ""))
            IslandState.peek(kind, data, Settings.values.peek.hold.level, -1);
    }

    // -1 at rest: what its source says (PeekSource.rankOf), else its PeekSpec's rank
    function shownPriority(): int {
        if (IslandState.mode !== "peek")
            return -1;
        const kind = IslandState.peekKind;
        const owner = sources.find(s => s.kinds.includes(kind)) ?? null;
        return owner !== null ? owner.rankOf(kind, IslandState.peekData) : specRank(kind);
    }

    function specRank(kind: string): int {
        return priorities[PeekKinds.byKind(kind)?.rank];
    }

    // Shows now or never, for peek.hold.status
    function status(kind: string, data: var): void {
        statusFor(kind, data, Settings.values.peek.hold.status);
    }

    // `hold` ms, 0: until ended or dismissed (the idle countdown ends itself)
    function statusFor(kind: string, data: var, hold: int): void {
        if (!Settings.values.peek.status || !allowed(PeekKinds.byKind(kind)?.fullscreen ?? ""))
            return;
        const shown = shownPriority();
        if (shown === priorities.level || shown === -1 || shown >= priorities.status)
            IslandState.peek(kind, data, hold, -1);
    }

    function addSource(s: PeekSource): void {
        sources = sources.concat([s]);
    }

    // Its peek showing ends ("dismissed")
    function removeSource(s: PeekSource): void {
        sources = sources.filter(x => x !== s);
        if (IslandState.mode === "peek" && s.kinds.includes(IslandState.peekKind))
            IslandState.closeWith("dismissed");
    }

    // Turn to the source whose waiting peek ranks first and may show now (first registered on a tie); it
    // decides whether its peek shows. With none, the showing peek hears from its source (a summary with
    // nothing left ends).
    function pick(): void {
        const mode = IslandState.mode;
        if (mode !== "rest" && mode !== "peek")
            return;
        let winner = null;
        for (const s of sources) {
            if (s.bestRank >= 0 && (winner === null || s.bestRank < winner.bestRank) && s.mayShow())
                winner = s;
        }
        if (winner !== null) {
            winner.turn();
            return;
        }
        if (mode === "peek")
            sources.find(s => s.kinds.includes(IslandState.peekKind))?.turn();
    }

    // Once the events of this moment are in
    function pickLater(): void {
        Qt.callLater(root.pick);
    }

    Connections {
        target: IslandState

        // A source's peek held back meanwhile may take its place now
        function onPeekHeldChanged(): void {
            if (!IslandState.peekHeld)
                root.pickLater();
        }
        function onModeChanged(): void {
            if (IslandState.mode === "rest")
                root.pickLater();
        }
        // What a fullscreen window held back may peek
        function onFullscreenWindowChanged(): void {
            root.pickLater();
        }
    }
}

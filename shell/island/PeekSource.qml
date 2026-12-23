pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.registry

// A source of peeks that wait for their turn (a request open until answered, waiting notifications).
// Registers with Peeks while it exists; one that goes away takes its peek with it. A subtype sets `kinds`,
// `bestRank` and `holdsIsland` and gives next() and onEnded. rankOf(), mayShow() and turn() read the
// kind's PeekSpec; a source with rules of its own overrides them.
Scope {
    id: root

    property list<string> kinds
    // Of its peek waiting to show (Peeks.priorities); -1: none
    property int bestRank: -1
    // A pinned island doesn't close on its own meanwhile
    property bool holdsIsland: false

    // While bestRank >= 0: { kind, data, duration, first } as IslandState.peek() takes them
    function next(): var {
        return null;
    }

    // Its PeekSpec's
    function rankOf(kind: string, data: var): int {
        return Peeks.specRank(kind);
    }

    // The fullscreen rule for its PeekSpec's class
    function mayShow(): bool {
        return Peeks.allowed(PeekKinds.byKind(next().kind)?.fullscreen ?? "");
    }

    // Its peek shows at rest or over a lower-ranked peek, but not while the pointer holds that one (a click
    // meant for it must not land on the new one; Peeks picks again when the pointer leaves). Also called
    // while one of its peeks shows and none may show now: hence the bestRank check.
    function turn(): void {
        if (bestRank >= 0 && (IslandState.mode === "rest" || Peeks.shownPriority() > bestRank && !IslandState.peekHeld)) {
            const p = next();
            IslandState.peek(p.kind, p.data, p.duration, p.first);
        }
    }

    // IslandState.peekEnded for its kinds
    signal ended(kind: string, data: var, reason: string, remaining: int)

    Connections {
        target: IslandState

        function onPeekEnded(kind: string, data: var, reason: string, remaining: int): void {
            if (root.kinds.includes(kind))
                root.ended(kind, data, reason, remaining);
        }
    }

    Component.onCompleted: Peeks.addSource(root)
    Component.onDestruction: Peeks.removeSource(root)
}

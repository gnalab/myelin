pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.island
import qs.services

// Notifications.queue as a peek source for kinds "notification" and "summary". Entries rank and
// pass the fullscreen check by their own kind (NotificationPeeks.kindOf), peek by priority, then in
// order; a higher one pushes the showing one back into the queue with its time left.
//
// More waiting non-critical ones than notifications.collapse collapse into one summary peek
// (decided at the next pick). It counts them live; when it ends (timeout, dismissed, clicked) they
// leave the queue but stay in the history. Critical ones never collapse, nor under
// notifications.popups "replace".
PeekSource {
    id: root

    // ms the pushed-aside summary had left; -1: none. Reset once too few are left to collapse.
    property int summaryLeft: -1
    // notifications.peek off, or something open under notifications.whileOpen "history"
    readonly property bool routeToHistory: !Settings.values.notifications.peek || Settings.values.notifications.whileOpen === "history" && Peeks.open

    kinds: ["notification", "summary"]
    bestRank: {
        const e = best();
        return e === null ? -1 : Peeks.priorities[NotificationPeeks.kindOf(e)];
    }

    // By the entry's kind; the summary and a gone entry by their PeekSpec rank
    function rankOf(kind: string, data: var): int {
        return kind === "notification" && data.entry ? Peeks.priorities[NotificationPeeks.kindOf(data.entry)] : Peeks.specRank(kind);
    }

    // best() takes only the ones that may peek now
    function mayShow(): bool {
        return true;
    }

    // The first of the highest priority among those that may peek now, or null
    function best(): NotificationEntry {
        let pick = null;
        for (const e of Notifications.queue) {
            if (Peeks.allowed(NotificationPeeks.kindOf(e)) && (pick === null || Peeks.priorities[NotificationPeeks.kindOf(e)] < Peeks.priorities[NotificationPeeks.kindOf(pick)]))
                pick = e;
        }
        return pick;
    }

    // Peeks best() from rest (or the summary when it collapses), over a lower-priority
    // notification peek, over one "replace" mode preempts, and a critical one over the summary.
    // Ends a summary with nothing left to stand for.
    function turn(): void {
        const mode = IslandState.mode;
        const e = best();
        const summary = mode === "peek" && IslandState.peekKind === "summary";
        if (summary && NotificationPeeks.collapsible.length === 0) {
            IslandState.closeWith("dismissed");
            return;
        }
        if (e === null)
            return;
        if (mode === "rest") {
            if (collapses(e))
                showSummary();
            else
                show(e);
            return;
        }
        if (summary) {
            if (e.critical)
                show(e);
            return;
        }
        const shown = Notifications.showing;
        if (IslandState.peekKind !== "notification" || shown === null)
            return;
        if (Notifications.preempts(e)) {
            // take() finishes the one showing, so its peekEnded has nothing to put back
            const first = e.remaining;
            Notifications.take(e);
            IslandState.peek("notification", {
                entry: e
            }, Notifications.peekDuration(e), first > 0 ? first : -1);
        } else if (Peeks.priorities[NotificationPeeks.kindOf(e)] < Peeks.priorities[NotificationPeeks.kindOf(shown)]) {
            show(e);
        }
    }

    // Show the summary instead of `e` (notifications.collapse 0: never)
    function collapses(e: NotificationEntry): bool {
        const max = Settings.values.notifications.collapse;
        return !e.critical && max > 0 && NotificationPeeks.collapsible.length > max && Notifications.config.popups !== "replace";
    }

    // For its newest entry's peek time, or what it had left
    function showSummary(): void {
        IslandState.peek("summary", {}, Notifications.peekDuration(NotificationPeeks.newest), summaryLeft);
        summaryLeft = -1;
    }

    // Pushed aside (or opened under whileOpen "after"): keeps its entries waiting and its time
    // left. Otherwise they leave the queue.
    function summaryDone(reason: string, remaining: int): void {
        if (reason === "replaced" || reason === "opened" && Settings.values.notifications.whileOpen === "after") {
            summaryLeft = remaining > 0 ? remaining : -1;
            return;
        }
        summaryLeft = -1;
        Notifications.unqueue(NotificationPeeks.collapsible);
    }

    // Peeks `e` for its time left, if any; the showing peek ends "replaced" first
    function show(e: NotificationEntry): void {
        IslandState.peek("notification", {
            entry: e
        }, Notifications.peekDuration(e), e.remaining > 0 ? e.remaining : -1);
        if (IslandState.mode === "peek" && IslandState.peekData.entry === e)
            Notifications.take(e);
    }

    // Non-critical ones that waited longer than notifications.fullscreenWait leave the queue
    function leftFullscreen(): void {
        const wait = Settings.values.notifications.fullscreenWait * 1000;
        const now = Date.now();
        Notifications.unqueue(Notifications.queue.filter(e => !e.critical && (wait === 0 || now - e.time > wait)));
    }

    onEnded: (kind, data, reason, remaining) => {
        if (kind === "notification")
            Notifications.peekDone(data.entry ?? null, reason, remaining);
        else if (kind === "summary")
            summaryDone(reason, remaining);
    }

    Binding {
        target: Notifications
        property: "routeToHistory"
        value: root.routeToHistory
    }

    // Also creates the Notifications singleton (the server) at start
    Connections {
        target: Notifications

        // On any change: a critical one may arrive behind waiting ones
        function onQueueChanged(): void {
            Peeks.pickLater();
        }
        function onWithdrawn(entry: NotificationEntry): void {
            if (IslandState.mode === "peek" && IslandState.peekKind === "notification" && IslandState.peekData.entry === entry)
                IslandState.closeWith("dismissed");
        }
        function onRepeated(entry: NotificationEntry): void {
            if (IslandState.mode === "peek" && IslandState.peekData.entry === entry)
                IslandState.restartPeek();
        }
    }

    Connections {
        target: NotificationPeeks

        function onCollapsibleChanged(): void {
            if (NotificationPeeks.collapsible.length <= Settings.values.notifications.collapse)
                root.summaryLeft = -1;
        }
    }

    Connections {
        target: IslandState

        function onModeChanged(): void {
            if (IslandState.mode === "notifications")
                Notifications.markSeen();
        }
        function onFullscreenWindowChanged(): void {
            if (!IslandState.fullscreenWindow)
                root.leftFullscreen();
        }
    }
}

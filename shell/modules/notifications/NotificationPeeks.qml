pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

import qs.island

// Read-only views of Notifications.queue for SummaryPeek and NotificationSource.
Singleton {
    // What a summary peek stands for: waiting non-critical ones that may peek now
    readonly property list<NotificationEntry> collapsible: Notifications.queue.filter(e => !e.critical && Peeks.allowed(kindOf(e)))
    // Newest of them, or null
    readonly property NotificationEntry newest: collapsible.reduce((a, e) => a === null || e.time > a.time ? e : a, null)

    // "critical", "normal" or "low": a key of Peeks.priorities and Peeks.fullscreenKinds
    function kindOf(e: NotificationEntry): string {
        return e.critical ? "critical" : e.urgency === NotificationUrgency.Low ? "low" : "normal";
    }
}

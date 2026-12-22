pragma ComponentBehavior: Bound

import QtQuick

import qs.controls
import qs.island
import qs.lib
import qs.services
import qs.theme
import qs.widgets

import "History.js" as History

// Notification peek content (kind "notification", data: { entry }): "App · Summary" and one body
// line; the right slot shows progress and `+n` waiting, or under the pointer the first two actions
// (primary nearest the edge; wrapped below when too long, PeekContent.slotWraps). A click runs the
// action (notifications.peekClick "action") or opens the clickOpens target, else the notifications
// view with this entry selected. A right-click dismisses it. Empty while fading out after the
// notification is gone.
PeekContent {
    id: root

    // Null once the notification is gone
    readonly property NotificationEntry entry: info.entry ?? null
    // Under the pointer: the first two actions, primary first
    readonly property var actions: hovered && entry ? History.actionOrder(Array.from(entry.actions).slice(0, 2)) : []
    readonly property bool progressShown: actions.length === 0 && (entry?.progress ?? -1) >= 0
    readonly property bool countShown: actions.length === 0 && Notifications.queue.length > 0

    present: entry !== null
    title: entry ? [entry.appName, entry.summary].filter(t => t !== "").join(" · ") : ""
    titleColor: entry?.critical ? Theme.bad : Theme.ink
    line: entry ? Markup.plain(entry.body) : ""
    leadImage: entry?.image ?? ""
    leadIcon: entry?.appIcon ?? ""
    leadApp: entry?.appName ?? ""
    slotShown: progressShown || countShown || actions.length > 0
    slotWraps: true
    // Beside the lines the row runs right to left so the primary sits nearest the edge
    LayoutMirroring.enabled: actions.length > 0 && !below

    function clicked(): bool {
        if (Settings.values.notifications.peekClick === "action" && Notifications.invoke(entry, "")) {
            IslandState.closeWith("clicked");
            return true;
        }
        const id = entry?.entryId ?? "";
        IslandState.openPeekTarget(Notifications.clickTarget(entry));
        // The notifications view opened (as target or as fallback): it selects this entry
        if (IslandState.mode === "notifications")
            Notifications.focusId = id;
        return true;
    }

    function rightClicked(): void {
        Notifications.dismiss(entry);
    }

    function act(id: string): void {
        if (Notifications.invoke(entry, id))
            IslandState.closeWith("clicked");
    }

    Track {
        visible: root.progressShown
        implicitWidth: Theme.peekProgressWidth
        color: Theme.hover
        value: (root.entry?.progress ?? 0) / 100
    }

    Pill {
        visible: root.countShown
        text: "+" + Notifications.queue.length
    }

    Repeater {
        model: root.actions

        Button {
            required property var modelData
            required property int index

            kind: History.actionKind(index)
            text: History.actionLabel(modelData)
            onClicked: root.act(modelData.identifier)
        }
    }
}

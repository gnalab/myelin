// Notifications module runtime: the peek source, the shell's own notifications (failed launches,
// Bus.notify) and the `notifications` IPC target. The server lives in Notifications, gated there
// (the singleton outlives this Scope).
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

import qs.island
import qs.services

Scope {
    NotificationSource {}

    // A launch that failed within its first seconds: a low notification ("Blender · couldn't
    // start", "htop -d 5 · exited 1"); for a command typed with a leading space only a
    // peek, never kept in the history
    Connections {
        target: Launch

        function onFailed(name: string, icon: string, code: int, kind: string, keep: bool): void {
            Notifications.post({
                appName: name,
                icon: icon,
                summary: kind === "app" ? "couldn't start" : `exited ${code}`,
                urgency: NotificationUrgency.Low,
                transient: !keep
            });
        }
    }

    // Bus.notify (failed Wi-Fi join, low battery) lands in Notifications
    NotifySink {
        id: notifySink

        function post(d: var): void {
            Notifications.post(d);
        }

        Component.onCompleted: Bus.notifications = notifySink
    }

    // myelin ipc call notifications <function>; "latest": the one on the peek, else the newest
    IpcHandler {
        target: "notifications"

        function dismissLatest(): void {
            Notifications.dismiss(Notifications.latest());
        }
        function invokeLatest(): void {
            const e = Notifications.latest();
            if (Notifications.invoke(e, "") && IslandState.mode === "peek" && IslandState.peekData.entry === e)
                IslandState.closeWith("clicked");
        }
        function clear(): void {
            Notifications.clear();
        }
        function open(): void {
            Focus.open("notifications");
        }
        // Do not disturb: toggle (like the view's switch), on for `minutes` (0 = until turned
        // off), off, state as text
        function dnd(): void {
            Notifications.toggleDnd();
        }
        function dndOn(minutes: int): void {
            Notifications.setDnd(true, Math.max(0, minutes));
        }
        function dndOff(): void {
            Notifications.setDnd(false, 0);
        }
        function dndStatus(): string {
            if (!Notifications.dnd)
                return "off";
            return Notifications.dndUntil > 0 ? "on until " + Qt.formatDateTime(new Date(Notifications.dndUntil), "yyyy-MM-dd HH:mm") : "on";
        }
    }
}

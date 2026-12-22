pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Notifications

import qs.lib

// One notification as the shell keeps it (history, queue, peek), created by Notifications for an
// arrival or a restored history entry.
//
// `notif` links to the live notification: its in-place changes are copied in and its actions work.
// Restored entries have none. Notifications.removeEntry nulls the link first and Quickshell deletes
// the object after its closed() handlers, so everything here copes with a null `notif`.
QtObject {
    id: root

    // `<arrival ms>-<counter>`; the D-Bus id restarts at 1 each run, so it can't key the history
    property string entryId
    property Notification notif: null

    property string appName
    // Themed icon name, or "" (a file icon goes to the image)
    property string appIcon
    property string desktopEntry
    property string summary
    property string body
    // NotificationUrgency: 0 low, 1 normal, 2 critical
    property int urgency: 1
    // ms since the epoch of arrival, or of the last text update without progress
    property real time: 0
    // Saved copy in the image cache, or ""
    property string imageFile
    // Image URL while live (qsimage for image-data, file:// for a path), or ""
    property string liveImage
    // 0-100 from the "value" hint, -1 without one
    property int progress: -1
    // ms from the app: -1 = the server's choice, 0 = never expires
    property int expireTimeout: -1
    property bool resident: false
    // x-canonical-private-synchronous or x-dunst-stack-tag, "" if none
    property string stackTag
    property bool seen: false
    // False for a transient one: it only peeks
    property bool inHistory: true
    // ms its peek had left when pushed aside; its next peek shows that long. -1: full time.
    property int remaining: -1

    // Mute and group key: the desktop entry, else the app name
    readonly property string appKey: desktopEntry !== "" ? desktopEntry : appName
    readonly property bool critical: urgency === NotificationUrgency.Critical
    readonly property bool live: notif !== null
    readonly property var actions: notif ? notif.actions : []
    readonly property string image: imageFile !== "" ? Paths.url(imageFile) : liveImage

    // The app replaced the notification (replaces_id): once after all property changes, with
    // `changes` = { text, image, other, hints } (booleans)
    signal updated(var changes)
    // The notification closed; `notif` is about to be deleted
    signal closed(int reason)

    property var pending: null

    function note(what: string): void {
        if (pending === null) {
            pending = {};
            Qt.callLater(flush);
        }
        pending[what] = true;
    }

    function flush(): void {
        const changes = pending ?? {};
        pending = null;
        updated(changes);
    }

    property Connections watch: Connections {
        target: root.notif

        function onSummaryChanged(): void {
            root.note("text");
        }
        function onBodyChanged(): void {
            root.note("text");
        }
        function onAppNameChanged(): void {
            root.note("text");
        }
        function onAppIconChanged(): void {
            root.note("image");
        }
        function onImageChanged(): void {
            root.note("image");
        }
        function onUrgencyChanged(): void {
            root.note("text");
        }
        function onExpireTimeoutChanged(): void {
            root.note("other");
        }
        function onResidentChanged(): void {
            root.note("other");
        }
        function onHintsChanged(): void {
            root.note("hints");
        }
        function onClosed(reason: int): void {
            root.closed(reason);
        }
    }
}

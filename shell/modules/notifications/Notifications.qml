pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

import qs.services

import "History.js" as History

// The notification server (org.freedesktop.Notifications through Quickshell's NotificationServer):
// history, peek queue, Do not disturb and muted apps. NotificationSource picks which waiting entry
// peeks, takes it with take() and reports how its peek ended through peekDone().
//
// One process owns the bus name: mako, dunst or their D-Bus activation file must be gone. With the
// module off at start nothing creates this singleton and the name stays free. Turned off at run time,
// Quickshell keeps the name until the shell restarts (its server is never unregistered); what arrives
// meanwhile is accepted and dropped.
Singleton {
    id: root

    readonly property var config: Settings.values.notifications
    // ms within which the same app, text and urgency again is dropped
    readonly property int dedupeWindow: 3000

    // Newest first: the history and the transient ones that only peek (inHistory false)
    property list<NotificationEntry> entries: []
    readonly property list<NotificationEntry> history: entries.filter(e => e.inHistory)
    readonly property int unread: history.filter(e => !e.seen).length

    // Waiting to peek, in order of arrival; the island picks from it by priority
    property list<NotificationEntry> queue: []
    // On the peek (take() sets it, peekDone() clears it)
    property NotificationEntry showing: null

    // dndUntil: ms since the epoch; 0 = until turned off
    property bool dnd: false
    property real dndUntil: 0
    // Entry the view should select (NotificationPeek sets it on a click, the view clears it), or ""
    property string focusId: ""
    // notifications.muted: app keys (NotificationEntry.appKey) that go to the history without a peek
    readonly property list<string> mutedApps: config.muted
    // Why muteApp() and unmuteApp() cannot write overrides.json, or ""
    readonly property string muteBlocked: Settings.overridesBlocked
    // Set by NotificationSource: non-critical ones skip the peek, waiting ones leave the queue
    property bool routeToHistory: false

    // Added, after the rules ran
    signal arrived(NotificationEntry entry)
    // The entry on the peek went away (dismissed, withdrawn, replaced by a stack tag): end its peek
    signal withdrawn(NotificationEntry entry)
    // The same notification came again: its peek gets its full time again
    signal repeated(NotificationEntry entry)

    property int counter: 0
    property bool loaded: false

    // ---- Interface for the island ----

    // `e` (from the queue) replaces the peek showing: "replace" mode only, and never a
    // non-critical one over a critical one
    function preempts(e: NotificationEntry): bool {
        return config.popups === "replace" && showing !== null && e !== null && (e.critical || !showing.critical);
    }

    // Moves `e` from the queue to `showing` until peekDone(); the island reads e.remaining first.
    function take(e: NotificationEntry): NotificationEntry {
        if (e === null || !queue.includes(e))
            return null;
        // The replaced one's peekEnded arrives after `showing` moved on, so peekDone() won't
        // see it: finish it here.
        if (showing !== null) {
            const old = showing;
            showing = null;
            if (!old.inHistory)
                removeEntry(old, "dismiss");
        }
        queue = queue.filter(x => x !== e);
        e.remaining = -1;
        showing = e;
        return e;
    }

    // Timeout of `e` in ms, 0 = none (always for critical ones)
    function timeoutOf(e: NotificationEntry): int {
        const t = config.timeout;
        if (e.critical)
            return 0;
        if (config.respectAppTimeout && e.expireTimeout >= 0)
            return e.expireTimeout;
        return e.urgency === NotificationUrgency.Low ? t.low : t.normal;
    }

    // Full peek time of `e` in ms, 0 = until clicked or dismissed
    function peekDuration(e: NotificationEntry): int {
        const ms = timeoutOf(e);
        if (ms > 0 || e.critical || config.stickyNormal === "stay")
            return ms;
        const normal = config.timeout.normal;
        return normal > 0 ? normal : Settings.defaults.notifications.timeout.normal;
    }

    // No timeout: under history.keep "timeout" it stays in the history after its peek
    function sticky(e: NotificationEntry): bool {
        return timeoutOf(e) === 0;
    }

    // The peek of `e` ended: reason from IslandState.peekEnded, `remaining` in ms
    function peekDone(e: NotificationEntry, reason: string, remaining: int): void {
        if (e === null || e !== showing)
            return;
        showing = null;
        switch (reason) {
        case "replaced":
        case "opened":
            // Back to the queue front with its time left ("opened" empties the queue via markSeen)
            if (mayPeek(e)) {
                e.remaining = remaining;
                queue = [e, ...queue];
            } else if (!e.inHistory) {
                removeEntry(e, "dismiss");
            }
            break;
        case "clicked":
            e.seen = true;
            if (!e.inHistory)
                removeEntry(e, "dismiss");
            else
                saveHistory();
            break;
        case "timeout":
            if (!e.inHistory)
                removeEntry(e, "expire");
            else if (config.history.keep === "timeout" && !sticky(e))
                removeEntry(e, "expire");
            break;
        default:
            if (!e.inHistory)
                removeEntry(e, "dismiss");
        }
        // prune() spared it while it was on the peek
        prune();
    }

    // ---- Actions ----

    // Out of the history, and closed on D-Bus if live
    function dismiss(e: NotificationEntry): void {
        if (e !== null && entries.includes(e))
            removeEntry(e, "dismiss");
    }

    function dismissGroup(key: string): void {
        removeMany(entries.filter(e => e.inHistory && e.appKey === key));
    }

    function clear(): void {
        removeMany(history);
    }

    // Runs action `id`, or with "" the "default" one, else the first; false if none. Quickshell's
    // invoke() closes a non-resident notification itself (a second dismiss would fail).
    function invoke(e: NotificationEntry, id: string): bool {
        if (e === null || !e.live)
            return false;
        const actions = e.actions;
        let action = null;
        for (const a of actions) {
            if (a.identifier === (id || "default"))
                action = a;
        }
        if (action === null && id === "" && actions.length > 0)
            action = actions[0];
        if (action === null)
            return false;
        e.seen = true;
        action.invoke();
        return true;
    }

    // A notification from the shell itself (failed launches, Bus.notify; wired in Main.qml):
    // d = { appName, icon (name or image file), summary, body, urgency, transient (peek only,
    // never saved) }. No D-Bus link, no actions.
    function post(d: var): void {
        const now = Date.now();
        const icon = str(d.icon);
        const e = made({
            id: `${now}-${++counter}`,
            appName: d.appName,
            appIcon: iconName(icon),
            summary: d.summary,
            body: d.body,
            urgency: d.urgency,
            time: now
        });
        const file = filePath(icon);
        e.liveImage = file !== "" ? "file://" + file : "";
        e.inHistory = d.transient !== true;
        if (!e.inHistory && !mayPeek(e)) {
            e.destroy();
            return;
        }
        add(e, -1);
    }

    // State a click on an action-less peek opens: `open` of the first notifications.clickOpens
    // rule whose app and summary match (whole text, any case; a missing field matches all), or "".
    // IslandState checks the name.
    function clickTarget(e: NotificationEntry): string {
        if (e === null)
            return "";
        const same = (want, have) => want === undefined || want.toLowerCase() === have.toLowerCase();
        const rule = config.clickOpens.find(r => same(r.app, e.appName) && same(r.summary, e.summary));
        return rule ? rule.open : "";
    }

    // The view opened: all seen, nothing left to peek
    function markSeen(): void {
        for (const e of entries)
            e.seen = true;
        const dropped = queue;
        queue = [];
        removeMany(dropped.filter(e => !e.inHistory));
        saveHistory();
    }

    function latest(): NotificationEntry {
        return showing ?? (history.length > 0 ? history[0] : null);
    }

    // View switch and IPC `dnd`: on for notifications.dnd.duration minutes, or off
    function toggleDnd(): void {
        setDnd(!dnd, config.dnd.duration);
    }

    // minutes 0: until turned off
    function setDnd(on: bool, minutes: int): void {
        dndUntilTime(on, on && minutes > 0 ? Date.now() + minutes * 60000 : 0);
    }

    // Step buttons: extends a timed end by `minutes` (from now if it passed: the minute tick
    // ends it up to a minute late), else on until now plus `minutes`
    function addDnd(minutes: int): void {
        const from = dnd && dndUntil > 0 ? Math.max(dndUntil, Date.now()) : Date.now();
        dndUntilTime(true, from + minutes * 60000);
    }

    // Minus button, timed DnD only: `minutes` earlier; an end at or before now turns it off
    function subtractDnd(minutes: int): void {
        if (!dnd || dndUntil <= 0)
            return;
        const until = dndUntil - minutes * 60000;
        if (until <= Date.now())
            setDnd(false, 0);
        else
            dndUntilTime(true, until);
    }

    // Until the next notifications.dnd.morning (HH:MM)
    function setDndUntilMorning(): void {
        const [h, m] = config.dnd.morning.split(":").map(Number);
        const until = new Date();
        until.setHours(h, m, 0, 0);
        if (until.getTime() <= Date.now())
            until.setDate(until.getDate() + 1);
        dndUntilTime(true, until.getTime());
    }

    function dndUntilTime(on: bool, until: real): void {
        dnd = on;
        dndUntil = on ? until : 0;
        dropHeldBack();
        saveState();
    }

    function muteApp(key: string): void {
        if (key !== "" && !mutedApps.includes(key))
            setMuted([...mutedApps, key]);
    }

    function unmuteApp(key: string): void {
        setMuted(mutedApps.filter(k => k !== key));
    }

    // Writes notifications.muted to overrides.json (Settings.setOverride refuses lists); a list
    // equal to the settings files' removes the override. No-op while muteBlocked.
    function setMuted(list: var): void {
        if (muteBlocked !== "")
            return;
        const key = "notifications.muted";
        const same = JSON.stringify(Settings.valueIn(Settings.below, key)) === JSON.stringify(list);
        Settings.commit(Settings.edited(Settings.overrides, key, same ? undefined : list));
    }

    onMutedAppsChanged: dropHeldBack()
    onRouteToHistoryChanged: dropHeldBack()

    // Out of the queue without a peek; a transient one is dismissed
    function unqueue(list: var): void {
        const gone = new Set(list);
        queue = queue.filter(e => !gone.has(e) || keepOutOfQueue(e));
    }

    // A muted app's { name, icon, image }, see History.appInfo
    function appInfo(key: string): var {
        return History.appInfo(key, history, k => {
            const d = DesktopEntries.heuristicLookup(k);
            return d ? {
                name: d.name,
                icon: d.icon
            } : null;
        });
    }

    // Body markup for a StyledText label: line breaks kept, <img> removed (it could load any
    // file or URL)
    function styledText(markup: string): string {
        return markup.replace(/<img\b[^>]*>/gi, "").replace(/\n/g, "<br>");
    }

    // Opens http(s) and mailto links only, through Launch (own scope: the browser outlives a
    // shell restart)
    function openLink(url: string): void {
        if (/^(https?|mailto):/i.test(url))
            Launch.run(["xdg-open", url], {
                id: "xdg-open",
                name: "xdg-open"
            });
    }

    // ---- Inside ----

    // filter() callback: always false; a transient entry is dismissed as well
    function keepOutOfQueue(e: NotificationEntry): bool {
        if (!e.inHistory)
            Qt.callLater(() => root.dismiss(e));
        return false;
    }

    // Not for a muted app; under DnD or routeToHistory only a critical one
    function mayPeek(e: NotificationEntry): bool {
        if (mutedApps.includes(e.appKey))
            return false;
        if (routeToHistory && !e.critical)
            return false;
        return !dnd || e.critical && config.dnd.allowCritical;
    }

    // Waiting ones that may no longer peek leave the queue
    function dropHeldBack(): void {
        queue = queue.filter(e => mayPeek(e) || keepOutOfQueue(e));
    }

    // Queues a peek of `e` at index `at` (-1: the end) with its full time
    function enqueue(e: NotificationEntry, at: int): void {
        e.remaining = -1;
        if (config.popups === "replace") {
            for (const x of queue)
                keepOutOfQueue(x);
            queue = [e];
            return;
        }
        const q = queue.slice();
        q.splice(at >= 0 ? at : q.length, 0, e);
        // Full (32): the oldest non-critical one waits in the history only
        if (q.length > 32) {
            const i = q.findIndex(x => !x.critical && x !== e);
            if (i >= 0) {
                const [dropped] = q.splice(i, 1);
                if (!dropped.inHistory)
                    Qt.callLater(() => root.dismiss(dropped));
            }
        }
        queue = q;
    }

    // Removes `e` everywhere. how: "dismiss" or "expire" close it on D-Bus; "silent" when it is
    // closing already (from its closed()). The link is cleared first so that closed() is a no-op.
    function removeEntry(e: NotificationEntry, how: string): void {
        const n = e.notif;
        e.notif = null;
        entries = entries.filter(x => x !== e);
        queue = queue.filter(x => x !== e);
        if (showing === e) {
            showing = null;
            withdrawn(e);
        }
        store.deleteImage(e.imageFile);
        if (n !== null && how === "dismiss")
            n.dismiss();
        else if (n !== null && how === "expire")
            n.expire();
        e.destroy();
        saveHistory();
    }

    // Dismisses many with one model change
    function removeMany(list: var): void {
        if (list.length === 0)
            return;
        const gone = new Set(list);
        const live = [];
        for (const e of list) {
            if (e.notif !== null)
                live.push(e.notif);
            e.notif = null;
            store.deleteImage(e.imageFile);
        }
        entries = entries.filter(x => !gone.has(x));
        queue = queue.filter(x => !gone.has(x));
        if (showing !== null && gone.has(showing)) {
            const s = showing;
            showing = null;
            withdrawn(s);
        }
        for (const n of live)
            n.dismiss();
        for (const e of list)
            e.destroy();
        saveHistory();
    }

    // File path from "image://icon//x.png" (Quickshell's image-path), "file:///x.png" or "/x.png", else ""
    function filePath(v: string): string {
        if (v.startsWith("image://icon/"))
            v = v.substring(13);
        if (v.startsWith("file://"))
            return decodeURIComponent(v.substring(7));
        return v.startsWith("/") ? v : "";
    }

    // An icon name from an image or icon value, "" if it is a file or a URL
    function iconName(v: string): string {
        if (v.startsWith("image://icon/"))
            v = v.substring(13);
        return v === "" || v.startsWith("/") || v.includes("://") ? "" : v;
    }

    // Copies `n` into `e`. image and app_icon may each be Quickshell's image-data URL
    // (image://qsimage/..., dies with the notification), a file (screenshot tools send it as
    // app_icon) or an icon name.
    function fill(e: NotificationEntry, n: Notification): void {
        const hints = n.hints;
        const image = n.image;
        const imageFile = filePath(image);
        const iconFile = filePath(n.appIcon);
        e.appName = n.appName;
        e.appIcon = iconName(n.appIcon) || iconName(image);
        e.desktopEntry = n.desktopEntry;
        e.summary = n.summary;
        e.body = n.body;
        e.urgency = n.urgency;
        e.expireTimeout = n.expireTimeout;
        e.resident = n.resident;
        e.liveImage = image.startsWith("image://qsimage/") ? image : imageFile !== "" ? "file://" + imageFile : iconFile !== "" ? "file://" + iconFile : "";
        const value = hints.value;
        e.progress = typeof value === "number" && value >= 0 ? Math.min(100, Math.round(value)) : -1;
        e.stackTag = String(hints["x-canonical-private-synchronous"] ?? hints["x-dunst-stack-tag"] ?? "");
    }

    function saveImage(e: NotificationEntry): void {
        if (!e.inHistory || e.liveImage === "")
            return;
        const old = e.imageFile;
        store.saveImage(e.liveImage, `${e.entryId}-${++counter}`, path => {
            if (!root.entries.includes(e)) {
                store.deleteImage(path);
                return;
            }
            e.imageFile = path;
            if (old !== "" && old !== path)
                store.deleteImage(old);
            root.saveHistory();
        });
    }

    function receive(n: Notification): void {
        const key = n.desktopEntry !== "" ? n.desktopEntry : n.appName;
        const now = Date.now();

        // A repeat within dedupeWindow is dropped (left untracked, Quickshell closes it); the
        // earlier entry's peek gets its full time again
        const same = entries.find(x => x.appKey === key && x.summary === n.summary && x.body === n.body && x.urgency === n.urgency && now - x.time < dedupeWindow);
        if (same) {
            same.remaining = -1;
            if (same === showing)
                repeated(same);
            return;
        }

        const e = entryComponent.createObject(root, {
            entryId: `${now}-${++counter}`,
            time: now,
            inHistory: !n.transient
        });
        fill(e, n);

        if (!e.inHistory && !mayPeek(e)) {
            e.destroy();
            return;
        }
        n.tracked = true;
        e.notif = n;
        e.updated.connect(changes => root.update(e, changes));
        e.closed.connect(() => root.removeEntry(e, "silent"));

        // A stack tag replaces the app's earlier entry with that tag, in its queue or peek place
        let at = -1;
        if (e.stackTag !== "") {
            const old = entries.find(x => x.live && x.appKey === e.appKey && x.stackTag === e.stackTag);
            if (old) {
                at = old === showing ? 0 : queue.indexOf(old);
                removeEntry(old, "dismiss");
            }
        }

        add(e, at);
    }

    // Adds `e` first and queues it at `at` (-1: the end) when it may peek
    function add(e: NotificationEntry, at: int): void {
        entries = [e, ...entries];
        if (mayPeek(e))
            enqueue(e, at);
        saveImage(e);
        prune();
        saveHistory();
        arrived(e);
    }

    // The app replaced it (replaces_id). New text moves it to the top with a new time, unless it
    // carries a progress value (a download counting up stays in place).
    function update(e: NotificationEntry, changes: var): void {
        const n = e.notif;
        if (n === null)
            return;
        const summaryChanged = n.summary !== e.summary;
        const textChanged = summaryChanged || n.body !== e.body;
        fill(e, n);
        if (changes.image)
            saveImage(e);
        if (textChanged) {
            e.seen = false;
            e.remaining = -1;
            if (e.progress < 0) {
                e.time = Date.now();
                entries = [e, ...entries.filter(x => x !== e)];
            }
        }
        if (e === showing) {
            if (textChanged)
                repeated(e);
        } else if (!queue.includes(e) && mayPeek(e)) {
            const mode = config.repeekOnUpdate;
            // A progress change alone never peeks again
            if (mode === "always" && (textChanged || changes.image || changes.other) || mode === "summary" && summaryChanged)
                enqueue(e, -1);
        }
        saveHistory();
    }

    // Applies history.max and history.maxAgeDays; spares the entry on the peek
    function prune(): void {
        const days = config.history.maxAgeDays;
        const oldest = days > 0 ? Date.now() - days * 86400000 : 0;
        const kept = history;
        const drop = kept.filter((e, i) => i >= config.history.max || e.time < oldest);
        removeMany(drop.filter(e => e !== showing));
    }

    function checkDnd(): void {
        if (dnd && dndUntil > 0 && Date.now() >= dndUntil)
            setDnd(false, 0);
    }

    function saveHistory(): void {
        if (!loaded)
            return;
        store.saveHistory(history.map(e => ({
                    id: e.entryId,
                    appName: e.appName,
                    appIcon: e.appIcon,
                    desktopEntry: e.desktopEntry,
                    summary: e.summary,
                    body: e.body,
                    urgency: e.urgency,
                    time: e.time,
                    imageFile: e.imageFile,
                    progress: e.progress,
                    seen: e.seen
                })));
    }

    function saveState(): void {
        store.saveState({
            dnd: dnd,
            dndUntil: dndUntil
        });
    }

    function str(v: var): string {
        return typeof v === "string" ? v : "";
    }

    // An unlinked entry from the history file's form (id, appName, appIcon, ...); a missing or
    // mistyped field gets its default
    function made(d: var): NotificationEntry {
        return entryComponent.createObject(root, {
            entryId: d.id,
            appName: str(d.appName),
            appIcon: str(d.appIcon),
            desktopEntry: str(d.desktopEntry),
            summary: str(d.summary),
            body: str(d.body),
            urgency: typeof d.urgency === "number" ? d.urgency : NotificationUrgency.Normal,
            time: typeof d.time === "number" ? d.time : 0,
            imageFile: str(d.imageFile).startsWith(store.imageDir + "/") ? d.imageFile : "",
            progress: typeof d.progress === "number" ? d.progress : -1,
            seen: d.seen === true
        }) as NotificationEntry;
    }

    // Merges the saved history, sorted by time, skipping ids already present
    function restore(list: var): void {
        const have = new Set(entries.map(e => e.entryId));
        const restored = [];
        for (const d of list) {
            if (typeof d !== "object" || d === null || typeof d.id !== "string" || have.has(d.id))
                continue;
            restored.push(made(d));
        }
        entries = [...entries, ...restored].sort((a, b) => b.time - a.time);
        loaded = true;
        prune();
        store.sweepImages(entries.map(e => e.imageFile).filter(f => f !== ""));
        saveHistory();
    }

    // Timed DnD ends on the minute tick (a long one-shot timer would stop during suspend)
    Connections {
        target: Clock

        function onNowChanged(): void {
            root.checkDnd();
        }
    }

    readonly property bool persist: config.history.persist

    // On: save once the store has the new value. Off: the store deletes the files.
    onPersistChanged: {
        if (persist) {
            Qt.callLater(saveHistory);
        } else {
            for (const e of entries)
                e.imageFile = "";
        }
    }

    NotificationStore {
        id: store

        persist: root.persist
        onHistoryLoaded: list => root.restore(list)
        onStateLoaded: state => {
            root.dnd = state.dnd === true;
            root.dndUntil = typeof state.dndUntil === "number" ? state.dndUntil : 0;
            root.checkDnd();
        }
    }

    property Component entryComponent: Component {
        NotificationEntry {}
    }

    // The singleton outlives the module turned off at run time; the server does not
    LazyLoader {
        active: Settings.moduleOn("notifications")

        NotificationServer {
            // The history file covers a reload; kept objects would each get a second entry
            keepOnReload: false
            actionsSupported: true
            imageSupported: true
            bodyMarkupSupported: true
            bodyHyperlinksSupported: true
            persistenceSupported: true

            onNotification: n => root.receive(n)
        }
    }
}

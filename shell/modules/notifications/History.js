.pragma library
.import "../../lib/Url.js" as Url

// History rules shared by the notifications view, Notifications and the gallery fixture. An entry
// is a NotificationEntry or any object with appKey, appName, appIcon, critical, time, body, progress.

// A new array, newest first; with `criticalFirst` critical ones before all others
function order(list, criticalFirst) {
    const rank = e => criticalFirst && e.critical ? 1 : 0;
    return Array.from(list).sort((a, b) => rank(b) - rank(a) || b.time - a.time);
}

// The history by app: [{ key, appName, appIcon, entries }]; entries and groups both in order()
function groups(history, criticalFirst) {
    const byKey = {};
    const out = [];
    for (const e of order(history, criticalFirst)) {
        let g = byKey[e.appKey];
        if (!g) {
            g = byKey[e.appKey] = {
                key: e.appKey,
                appName: e.appName,
                appIcon: e.appIcon,
                entries: []
            };
            out.push(g);
        }
        g.entries.push(e);
    }
    return out;
}

// All entries while open (`open`: app key -> true), else the first
function shown(group, open) {
    return open[group.key] === true ? group.entries : group.entries.slice(0, 1);
}

// Entries the view shows, top to bottom: grouped, each group's shown(); else all in order()
function visible(groups, open, grouped, criticalFirst) {
    if (!grouped)
        return order(groups.reduce((all, g) => all.concat(g.entries), []), criticalFirst);
    return groups.reduce((all, g) => all.concat(shown(g, open)), []);
}

// "now", "5m", "2h", "3d" from `time` to `now` (ms)
function age(now, time) {
    const s = (now - time) / 1000;
    if (s < 60)
        return "now";
    if (s < 3600)
        return Math.floor(s / 60) + "m";
    if (s < 86400)
        return Math.floor(s / 3600) + "h";
    return Math.floor(s / 86400) + "d";
}

// Body plus " · n%" with a progress value
function bodyLine(e) {
    const percent = e.progress >= 0 ? e.progress + "%" : "";
    return [e.body, percent].filter(s => s !== "").join(" · ");
}

// The action's text; "Open" for a default action without one
function actionLabel(a) {
    return a.identifier === "default" && a.text === "" ? "Open" : a.text;
}

// Button order: the default action first, the others as the app lists them
function actionOrder(actions) {
    const all = Array.from(actions);
    return all.filter(a => a.identifier === "default").concat(all.filter(a => a.identifier !== "default"));
}

// Button.kind by place in actionOrder(): the first is primary
function actionKind(index) {
    return index === 0 ? "primary" : "secondary";
}

// { name, named, icon, image } of app key `key`: from its newest entry in `history`, else from
// `lookup(key)` ({ name, icon } or null), else the key itself with `named` false. `icon` is a
// themed name; a file icon comes as `image` (file:// URL).
function appInfo(key, history, lookup) {
    let newest = null;
    for (const e of history) {
        if (e.appKey === key && (newest === null || e.time > newest.time))
            newest = e;
    }
    const entry = lookup(key);
    const name = newest?.appName || entry?.name || key;
    const icon = newest?.appIcon || entry?.icon || "";
    const file = icon.startsWith("/");
    return {
        name: name,
        named: !!(newest?.appName || entry?.name),
        icon: file ? "" : icon,
        image: file ? Url.fromPath(icon) : ""
    };
}

// `open` of the first notifications.clickOpens rule whose app and summary match `e` (whole text,
// any case; a missing field matches all), or ""; "" for a null `e`
function clickTarget(rules, e) {
    if (e === null)
        return "";
    const same = (want, have) => want === undefined || want.toLowerCase() === have.toLowerCase();
    const rule = rules.find(r => same(r.app, e.appName) && same(r.summary, e.summary));
    return rule ? rule.open : "";
}

// Body markup for a StyledText label: line breaks kept, <img> removed (it could load any file or
// URL)
function styledText(markup) {
    return markup.replace(/<img\b[^>]*>/gi, "").replace(/\n/g, "<br>");
}

// "Off", "On", "On until HH:mm" (today) or "On until ddd HH:mm". `until` in ms since the epoch
// (0: no end), `now` a Date.
function dndText(dnd, until, now) {
    if (!dnd)
        return "Off";
    if (until <= 0)
        return "On";
    const end = new Date(until);
    const sameDay = end.toDateString() === now.toDateString();
    return "On until " + Qt.formatDateTime(end, sameDay ? "HH:mm" : "ddd HH:mm");
}

// "+15m", "+1h", "+1h 30m"
function stepLabel(minutes) {
    const h = Math.floor(minutes / 60);
    const m = minutes % 60;
    return "+" + [h > 0 ? h + "h" : "", m > 0 || h === 0 ? m + "m" : ""].filter(s => s !== "").join(" ");
}

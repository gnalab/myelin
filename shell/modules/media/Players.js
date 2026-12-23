.pragma library
.import "../../lib/Hide.js" as Hide

// Rules Media, the media view and the gallery's Media share. A player is Quickshell's MprisPlayer or a
// gallery plain object of the same shape.

// Its bus name's own part: "kdeconnect" in org.mpris.MediaPlayer2.kdeconnect.mpris_000001
function busName(p) {
    const prefix = "org.mpris.MediaPlayer2.";
    const name = p.dbusName ?? "";
    return (name.startsWith(prefix) ? name.slice(prefix.length) : name).split(".")[0];
}

// `hide` (media.hide) names its identity, desktop entry or bus name's own part, any case
function hidden(p, hide) {
    return Hide.named(hide, [p.identity, p.desktopEntry, busName(p)]);
}

// Players that only stand for another (playerctld forwards to the one last active): never shown
const proxies = ["playerctld"];

function shown(players, hide) {
    return players.filter(p => !proxies.includes(busName(p)) && !hidden(p, hide));
}

function playing(players) {
    return players.find(p => p.isPlaying) ?? null;
}

// The one last used or started (highest stampOf(p); 0: never); none stamped: the one playing, else the
// first; null without players
function current(players, stampOf) {
    let best = null;
    let top = 0;
    for (const p of players) {
        const s = stampOf(p);
        if (s > top) {
            best = p;
            top = s;
        }
    }
    return best ?? playing(players) ?? players[0] ?? null;
}

// `delta` steps after `cur`, wrapping; null without players
function step(players, cur, delta) {
    const n = players.length;
    if (n === 0)
        return null;
    const i = players.indexOf(cur);
    return players[((i < 0 ? 0 : i + delta) % n + n) % n];
}

// Chips and the rest behind "+n": all while at most `max` (media.players), else the first `max` with the
// current one swapped into the last chip when not among them
function split(players, cur, max) {
    if (players.length <= max)
        return {
            chips: players,
            more: []
        };
    let chips = players.slice(0, max);
    if (cur !== null && !chips.includes(cur))
        chips = chips.slice(0, max - 1).concat([cur]);
    return {
        chips: chips,
        more: players.filter(p => !chips.includes(p))
    };
}

// Plays while another one is current: a dot on its chip
function background(p, cur) {
    return p.isPlaying && p !== cur;
}

function timed(p) {
    return p !== null && p.positionSupported && p.lengthSupported && p.length > 0;
}

// Its window among `windows` (appId, title): app id is its desktop entry, or that plus a suffix ("zen" runs
// as "zen-beta"), any case; of several, the one whose title holds the track's title, else the first
function windowOf(p, windows) {
    const entry = (p?.desktopEntry ?? "").toLowerCase();
    if (entry === "")
        return null;
    const own = (windows ?? []).filter(w => {
        const id = (w.appId ?? "").toLowerCase();
        return id === entry || id.startsWith(entry + "-");
    });
    const title = p.trackTitle ?? "";
    return own.find(w => title !== "" && (w.title ?? "").includes(title)) ?? own[0] ?? null;
}

// Play/pause, previous, next, seek (only with a known length), raise (itself, or a window in `windows`)
function can(p, windows) {
    return {
        toggle: p !== null && p.canTogglePlaying,
        previous: p !== null && p.canGoPrevious,
        next: p !== null && p.canGoNext,
        seek: timed(p) && p.canSeek,
        raise: p !== null && (p.canRaise || windowOf(p, windows) !== null)
    };
}

// For its players' Menu entry: "playing", else "paused" or (`stopped`) "stopped"
function detail(p, stopped) {
    if (p.isPlaying)
        return "playing";
    return stopped ? "stopped" : "paused";
}

// What the VPN panel derives from its sources (Vpn.qml and its gallery
// fixture alike): the title, the subtitle and whether any is connected;
// and a source's missing tool as the panel's Missing shows it.
.pragma library
.import "../../lib/Exit.js" as Exit

// What the panel looks for with vpn.sources empty (its empty state's reason)
var findable = "NetworkManager, Tailscale or vpn.command.status";

function connected(sources) {
    return sources.some(s => s.connected);
}

function connecting(sources) {
    return sources.some(s => s.connecting);
}

function title(sources) {
    return connected(sources) ? "VPN connected" : connecting(sources) ? "VPN connecting" : "VPN disconnected";
}

// The connected sources' subtitles joined; while none is: the names of the
// rows that connect, else the one source's own line ("" for several)
function subtitle(sources) {
    const on = sources.filter(s => s.connected).map(s => s.subtitle).filter(t => t !== "");
    if (on.length > 0)
        return on.join(" · ");
    const up = [];
    for (const s of sources)
        for (const r of s.rows)
            if (r.connecting)
                up.push(r.name);
    if (up.length > 0)
        return up.join(" · ");
    return sources.length === 1 ? sources[0].subtitle : "";
}

// A missing tool as Missing shows it (Exit.notFound): `note` is a failure's
// text (Exit.missingText names the command; any other line, such as a
// daemon not running, shows as it is), `reason` what it costs
function missing(note, reason) {
    const cmd = Exit.missingCmd(note);
    return cmd !== "" ? Exit.notFound(cmd, reason) : {
        text: note,
        reason: reason
    };
}

// The sources the header's switch turns to `on` with several sources: on,
// the first one that can be switched; off, every connected one that can
function switched(sources, on) {
    const can = sources.filter(s => s.canToggle && !s.busy);
    return on ? can.slice(0, 1) : can.filter(s => s.connected);
}

// A source's row by id, or null
function row(sources, kind, id) {
    const s = sources.find(x => x.kind === kind);
    return s ? s.rows.find(r => r.id === id) ?? null : null;
}

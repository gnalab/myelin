// VPN panel state derived from its sources, shared by Vpn.qml and its gallery fixture.
.pragma library
.import "../../lib/Exit.js" as Exit

// Empty state reason with vpn.sources empty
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

// Connected sources' subtitles; else the connecting rows' names; else a single source's line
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

// A failure `note` as Missing shows it (command from Exit.missingText, else the line as is);
// `reason`: what it costs
function missing(note, reason) {
    const cmd = Exit.missingCmd(note);
    return cmd !== "" ? Exit.notFound(cmd, reason) : {
        text: note,
        reason: reason
    };
}

// Sources the header switch toggles: on, the first switchable; off, every connected switchable one
function switched(sources, on) {
    const can = sources.filter(s => s.canToggle && !s.busy);
    return on ? can.slice(0, 1) : can.filter(s => s.connected);
}

function row(sources, kind, id) {
    const s = sources.find(x => x.kind === kind);
    return s ? s.rows.find(r => r.id === id) ?? null : null;
}

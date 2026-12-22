// VpnCommand formats: the status line (waybar custom-module JSON) and vpn.command.* argv templates.
.pragma library

// Waybar's { text, alt, tooltip, class, percentage } plus optional connected, location, server,
// servers [{ name, latency }], killSwitch; null unless a JSON object. Without a `connected`
// boolean, "connected" (or "connecting") as a class or the alt decides.
function parse(line) {
    let o;
    try {
        o = JSON.parse(line);
    } catch (e) {
        return null;
    }
    if (o === null || typeof o !== "object" || Array.isArray(o))
        return null;
    const text = v => typeof v === "string" ? v : "";
    const classes = Array.isArray(o["class"]) ? o["class"].filter(c => typeof c === "string") : [text(o["class"])];
    const says = word => classes.includes(word) || o.alt === word;
    const servers = Array.isArray(o.servers) ? o.servers.filter(s => s !== null && typeof s === "object" && text(s.name) !== "").map(s => ({
                name: s.name,
                latency: latency(s.latency)
            })) : [];
    return {
        connected: typeof o.connected === "boolean" ? o.connected : says("connected"),
        connecting: says("connecting"),
        text: text(o.text),
        location: text(o.location),
        server: text(o.server),
        servers: servers,
        killSwitch: typeof o.killSwitch === "boolean" ? o.killSwitch : null
    };
}

// 12 -> "12 ms", a string as is, else ""
function latency(v) {
    if (typeof v === "number" && isFinite(v))
        return Math.round(v) + " ms";
    return typeof v === "string" ? v : "";
}

function lastLine(out) {
    const lines = out.split("\n").map(l => l.trim()).filter(l => l !== "");
    return lines.length > 0 ? lines[lines.length - 1] : "";
}

// Fills an argv template: an element exactly "{name}" becomes vars.name as one element (dropped
// when null or undefined); placeholders inside longer elements stay literal
function argv(template, vars) {
    const out = [];
    for (const el of template) {
        const m = /^\{([A-Za-z]+)\}$/.exec(el);
        if (m === null || !(m[1] in vars)) {
            out.push(el);
            continue;
        }
        const v = vars[m[1]];
        if (v !== null && v !== undefined)
            out.push(String(v));
    }
    return out;
}

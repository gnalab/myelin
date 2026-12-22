// Server panel model shared by Server.qml and its gallery fixture: sources from the settings, the
// servers they merge into, and the text under a server's name.
.pragma library

// Seconds between reads while the panel shows, per kind
var intervals = {
    local: 5,
    command: 30,
    prometheus: 15,
    node: 10,
    glances: 5,
    kuma: 60
};

// A URL's host, lower case ("[::1]" with its brackets), "" for none
function hostOf(url) {
    const m = /^[a-z]+:\/\/(\[[^\]]*\]|[^/:?#]*)/i.exec(url ?? "");
    return m ? m[1].toLowerCase() : "";
}

// `text` parsed as JSON, null when it isn't
function json(text) {
    try {
        return JSON.parse(text);
    } catch (e) {
        return null;
    }
}

// Name of a source without one: the URL's host, else "server" for a command, else "" (local
// fills in the host name)
function defaultName(s) {
    const host = typeof s.url === "string" ? hostOf(s.url) : "";
    return host !== "" ? host : s.kind === "command" ? "server" : "";
}

// Valid server.sources -> the settings' fields plus id (index), name and interval defaults
function normalize(list) {
    return (Array.isArray(list) ? list : []).map((s, i) => Object.assign({}, s, {
                id: i,
                name: typeof s.name === "string" && s.name !== "" ? s.name : defaultName(s),
                interval: typeof s.interval === "number" ? s.interval : intervals[s.kind] ?? 30
            }));
}

var bad = ["down", "unreachable", "auth", "error", "missing"];

// Source results ({ name, kind, state, note, uptime, cpu, mem, disk, load, services, stale }) ->
// servers by name, in first-seen order. Each number comes from the first source that has it,
// services are concatenated (unknown from a failed source), the state is the first source's, and
// each later failed or loading source adds a note ("Command: error").
function merge(results) {
    const out = [];
    for (const r of results) {
        if (!r)
            continue;
        let s = out.find(x => x.name === r.name);
        const failed = bad.includes(r.state);
        const services = (r.services ?? []).map(v => failed ? { name: v.name, state: "unknown" } : v);
        if (!s) {
            out.push(Object.assign({}, r, {
                services: services
            }));
            continue;
        }
        for (const k of ["uptime", "cpu", "mem", "disk", "load"]) {
            if (s[k] < 0 && r[k] >= 0)
                s[k] = r[k];
        }
        s.services = s.services.concat(services);
        if (failed || r.state === "loading") {
            const what = `${r.kind.charAt(0).toUpperCase()}${r.kind.slice(1)}: ${r.state === "loading" ? "checking" : stateText(r.state)}`;
            s.note = s.note ? `${s.note} · ${what}` : what;
        }
        s.stale = s.stale || r.stale;
    }
    return out;
}

// "Up 14d · CPU 22% · Disk 61%" over the known `metrics`; `uptimeText` is Format.uptimeText
function summary(s, metrics, uptimeText) {
    const parts = [];
    for (const m of metrics) {
        const v = s[m];
        if (typeof v !== "number" || v < 0)
            continue;
        parts.push(m === "uptime" ? `Up ${uptimeText(v)}` : m === "load" ? `Load ${v.toFixed(2)}` : `${m === "cpu" ? "CPU" : m === "mem" ? "Mem" : "Disk"} ${Math.round(v)}%`);
    }
    return parts.join(" · ");
}

function stateText(state) {
    return {
        ok: "reachable",
        down: "down",
        unreachable: "unreachable",
        auth: "access denied",
        error: "error",
        nodata: "no data",
        loading: "checking",
        missing: "missing"
    }[state] ?? state;
}

// Shown as down (the dock icon turns bad)
function isDown(s) {
    return bad.includes(s.state);
}

function anyDown(servers) {
    return servers.some(isDown);
}

function serviceText(state) {
    return {
        up: "running",
        down: "stopped",
        pending: "pending",
        maintenance: "maintenance",
        unknown: "unknown"
    }[state] ?? state;
}

// A status command's last line -> { reachable, uptime, cpu, mem, disk, load, services } (numbers
// -1 when missing), or null unless it is a JSON object
function commandJson(line) {
    const o = json(line);
    if (o === null || typeof o !== "object" || Array.isArray(o))
        return null;
    const num = v => typeof v === "number" && isFinite(v) && v >= 0 ? v : -1;
    const services = Array.isArray(o.services) ? o.services.filter(v => v && typeof v.name === "string").map(v => ({
                name: v.name,
                state: ["up", "down", "pending", "maintenance", "unknown"].includes(v.state) ? v.state : typeof v.running === "boolean" ? (v.running ? "up" : "down") : "unknown"
            })) : [];
    return {
        reachable: o.reachable !== false,
        uptime: num(o.uptime),
        cpu: num(o.cpu),
        mem: num(o.mem),
        disk: num(o.disk),
        load: num(o.load),
        services: services
    };
}

.pragma library

// The power panel's actions; power.actions picks them and their order. `asks`: power.confirm applies. A new
// action also goes into power.actions' default in Module.qml (a manifest can't import this file).
const all = [
    { id: "awake", label: "Awake", asks: false },
    { id: "lock", label: "Lock", asks: false },
    { id: "sleep", label: "Sleep", asks: false },
    { id: "restart", label: "Restart", asks: true },
    { id: "shutdown", label: "Shut down", asks: true },
    { id: "logout", label: "Log out", asks: true }
];

// The actions `ids` names, in order; unknown and repeated ids are dropped with one warning through `log`
// (a .pragma library can't import qs.lib's Log)
function pick(ids, log) {
    const out = [];
    for (const id of ids) {
        const a = all.find(x => x.id === id);
        if (a === undefined)
            log.warnOnce("power", id, `unknown name "${id}" in power.actions, left out (known: ${all.map(x => x.id).join(", ")})`);
        else if (out.includes(a))
            log.warnOnce("power", "twice:" + id, `"${id}" named twice in power.actions, the later one left out`);
        else
            out.push(a);
    }
    return out;
}

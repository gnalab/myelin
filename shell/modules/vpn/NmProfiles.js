// Parsers for VpnNm: nmcli's profile list and failed `connection up`/`down` runs (nmcli runs with
// LC_ALL=C, so its messages are fixed English).
.pragma library
.import "../../lib/Exit.js" as Exit

// `nmcli -t -f NAME,UUID,TYPE,ACTIVE,DEVICE,STATE connection show` -> VPN and WireGuard profiles
// [{ name, uuid, type, active, state }] by name. `split` is Nmcli.fields.
function profiles(text, split) {
    const out = [];
    for (const line of text.split("\n")) {
        if (line.trim() === "")
            continue;
        const f = split(line);
        if (f.length < 6 || f[1] === "" || f[2] !== "vpn" && f[2] !== "wireguard")
            continue;
        out.push({
            name: f[0],
            uuid: f[1],
            type: f[2],
            active: f[3] === "yes",
            state: f[5]
        });
    }
    return out.sort((a, b) => a.name.localeCompare(b.name) || a.uuid.localeCompare(b.uuid));
}

// "vpn.secrets.password" -> "Password"
function label(id) {
    const last = id.split(".").pop() || id;
    return last.charAt(0).toUpperCase() + last.slice(1).replace(/[-_]/g, " ");
}

// Entries only an interactive login can fill (OpenConnect SSO, one-time codes)
function interactive(id) {
    return /cookie|gwcert|gateway|resolve|otp|token/i.test(id);
}

// A failed nmcli run -> { kind, text, asks }. kind: "missing", "daemon", "polkit", "ask" (asks:
// [{ id, label }] to type), "wrong" (sent secrets refused), "sso", "timeout", "gone", "failed".
// `code` 3: nmcli's --wait ran out; `sent`: secrets went with it; `common` is Nmcli.commonError.
function failure(code, err, sent, common, errorLine) {
    const exit = Exit.kind(code);
    if (exit === "missing")
        return { kind: "missing", text: Exit.failText(code, "nmcli", "nmcli"), asks: [] };
    const shared = common(code, err);
    if (shared !== "")
        return { kind: code === 8 ? "daemon" : "polkit", text: shared, asks: [] };
    if (code === 3 || exit === "timeout")
        return { kind: "timeout", text: "Timed out", asks: [] };
    if (code === 10)
        return { kind: "gone", text: "Profile not found", asks: [] };
    if (code === 5)
        return { kind: "failed", text: "Couldn't disconnect", asks: [] };
    if (code === 4) {
        const ids = [];
        const re = /password for '([^']+)' not given in 'passwd-file'/g;
        let m;
        while ((m = re.exec(err)) !== null) {
            if (!ids.includes(m[1]))
                ids.push(m[1]);
        }
        if (ids.some(interactive))
            return { kind: "sso", text: "Needs interactive login (use nm-applet)", asks: [] };
        const asks = ids.map(id => ({ id: id, label: label(id) }));
        const required = /Secrets were required/.test(err);
        if (sent && required && asks.length === 0)
            return { kind: "wrong", text: "Wrong password?", asks: [] };
        if (asks.length > 0)
            return { kind: "ask", text: "", asks: asks };
        if (required)
            return { kind: "ask", text: "", asks: [{ id: "vpn.secrets.password", label: "Password" }] };
    }
    return { kind: "failed", text: errorLine(err) || `nmcli failed (exit ${code})`, asks: [] };
}

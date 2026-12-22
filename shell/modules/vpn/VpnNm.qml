pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

import qs.lib

import "../../lib/Exit.js" as Exit
import "NmProfiles.js" as NmProfiles
import "VpnModel.js" as VpnModel

// VPN source "nm": NetworkManager VPN and WireGuard profiles, switched by uuid. While shown,
// `nmcli monitor` triggers a relist 300 ms after its last line, plus a safety poll every 60 s (30 s
// while viewing). Passwords without an agent are asked for (`asking`); typed values go to
// `connection up` on stdin as a passwd-file, never on argv, and are kept nowhere. nmcli runs with
// LC_ALL=C, all but `monitor` under `timeout`; its output is never logged, only failure kind and
// exit code.
Scope {
    id: root

    readonly property string kind: "nm"
    property bool live: false
    property bool viewing: false
    property bool listed: false
    property bool auto: false

    // From the last good list
    property var profiles: []
    readonly property bool present: found
    property bool found: false
    readonly property bool shown: live && (listed || auto && found)
    // "probing", "ready", "missing" (no nmcli), "daemon" (NetworkManager not running), "unknown"
    property string state: "probing"
    property string missingNote: ""
    // Profile id and action ("up"/"down") running
    property string actionId: ""
    property string action: ""
    // { id, text }
    property var failed: null
    // Cancelled profile: its up's failure is not shown
    property string cancelled: ""
    // { id, asks: [{ id, label }], wrong }
    property var asking: null
    property bool sentSecrets: false
    // probe() ran once; probeClock: since its last run
    property bool probed: false

    readonly property var env: ({
            LC_ALL: "C"
        })
    readonly property bool busy: upJob.busy || downJob.busy

    readonly property var source: {
        const rows = profiles.map(p => {
            const up = busy && actionId === p.uuid && action === "up" || p.state === "activating";
            const bad = failed !== null && failed.id === p.uuid;
            const ask = asking !== null && asking.id === p.uuid ? asking : null;
            return {
                id: p.uuid,
                name: p.name,
                detail: bad ? failed.text : p.type === "wireguard" ? "WireGuard" : "VPN",
                current: p.active && p.state === "activated",
                connecting: up,
                offline: false,
                error: bad,
                asks: ask !== null ? ask.asks : [],
                wrong: ask !== null && ask.wrong
            };
        });
        const on = rows.filter(r => r.current).map(r => r.name);
        return {
            kind: kind,
            title: "NetworkManager",
            status: state,
            note: state === "missing" ? missingNote : state === "daemon" ? "NetworkManager isn't running" : "",
            noteBad: state === "missing" || state === "daemon",
            missing: state === "missing" ? VpnModel.missing(missingNote, "NetworkManager's VPN profiles need it") : state === "daemon" ? VpnModel.missing("NetworkManager isn't running", "VPN profiles need it") : null,
            canCancel: true,
            hint: "",
            connected: on.length > 0,
            connecting: rows.some(r => r.connecting),
            busy: busy,
            canToggle: state === "ready" && profiles.length === 1,
            canPick: state === "ready",
            rowButtons: true,
            subtitle: on.length > 0 ? on.join(", ") : rows.length > 0 ? "Pick a profile to connect" : "",
            listTitle: "Profiles",
            rows: rows,
            emptyText: state === "ready" && rows.length === 0 ? "No VPN profiles" : "",
            killSwitch: null,
            canLogin: false,
            loginText: ""
        };
    }

    function list(): void {
        listJob.run();
    }

    // While not shown: at most once per 30 s
    function probe(): void {
        if (!live || shown || !auto || probed && probeClock.elapsedMs() < 30000)
            return;
        probed = true;
        probeClock.restart();
        listJob.run();
    }

    function refresh(): void {
        if (shown)
            list();
        else
            probe();
    }

    function toggle(on: bool): void {
        if (on && profiles.length === 1)
            pick(profiles[0].uuid);
        else if (!on)
            for (const p of profiles.filter(x => x.active))
                drop(p.uuid);
    }

    function pick(id: string): void {
        up(id, "");
    }

    function drop(id: string): void {
        if (!shown || busy)
            return;
        failed = null;
        actionId = id;
        action = "down";
        downJob.command = ["timeout", "40", "nmcli", "--wait", "30", "connection", "down", "uuid", id];
        downJob.run();
    }

    // `connection down` of a profile activating (here or elsewhere)
    function cancel(id: string): void {
        if (!shown || cancelJob.busy)
            return;
        cancelled = id;
        cancelJob.command = ["timeout", "40", "nmcli", "--wait", "30", "connection", "down", "uuid", id];
        cancelJob.run();
    }

    // Typed values { <entry id>: text }, used once
    function answer(id: string, values: var): void {
        if (asking === null || asking.id !== id)
            return;
        let secrets = "";
        for (const a of asking.asks)
            secrets += `${a.id}:${Nmcli.passwdValue(values[a.id] ?? "")}\n`;
        asking = Object.assign({}, asking, {
            wrong: false
        });
        up(id, secrets);
    }

    function cancelAsk(): void {
        asking = null;
    }

    function up(id: string, secrets: string): void {
        if (!shown || busy)
            return;
        failed = null;
        cancelled = "";
        if (secrets === "")
            asking = null;
        actionId = id;
        action = "up";
        sentSecrets = secrets !== "";
        upJob.command = ["timeout", "40", "nmcli", "--wait", "30", "connection", "up", "uuid", id].concat(sentSecrets ? ["passwd-file", "/dev/stdin"] : []);
        upJob.input = secrets;
        upJob.run();
    }

    // Logs only the kind and exit code, never what nmcli wrote
    function fail(what: string, code: int, err: string): var {
        const f = NmProfiles.failure(code, err, what === "up" && sentSecrets, Nmcli.commonError, Nmcli.errorLine);
        if (f.kind !== "ask")
            Log.warnOnce("vpn", `nm ${what} ${f.kind} ${code}`, `nmcli connection ${what}: ${f.kind} (exit ${code})`);
        return f;
    }

    // Sets the state for a missing tool or daemon; false for other failures
    function gone(f: var): bool {
        if (f.kind !== "missing" && f.kind !== "daemon")
            return false;
        state = f.kind;
        if (f.kind === "missing")
            missingNote = f.text;
        return true;
    }

    function ended(what: string, code: int, err: string): void {
        const id = actionId;
        action = "";
        if (what === "up" && cancelled === id && code !== 0) {
            cancelled = "";
            asking = null;
        } else if (code === 0) {
            if (what === "up")
                asking = null;
        } else {
            const f = fail(what, code, err);
            gone(f);
            if (f.kind === "ask") {
                // Secrets sent but more wanted: ask for all again
                const before = sentSecrets && asking !== null && asking.id === id ? asking.asks : [];
                asking = {
                    id: id,
                    asks: before.concat(f.asks.filter(a => !before.some(b => b.id === a.id))),
                    wrong: false
                };
            } else if (f.kind === "wrong" && asking !== null && asking.id === id) {
                asking = Object.assign({}, asking, {
                    wrong: true
                });
            } else {
                asking = null;
                failed = {
                    id: id,
                    text: f.text
                };
            }
        }
        sentSecrets = false;
        if (shown)
            list();
    }

    onShownChanged: {
        if (!shown) {
            asking = null;
            failed = null;
        }
    }
    onLiveChanged: if (live)
        Qt.callLater(probe)
    Component.onCompleted: if (live)
        Qt.callLater(probe)

    ElapsedTimer {
        id: probeClock
    }

    Job {
        id: listJob

        command: ["timeout", "10", "nmcli", "-t", "-f", "NAME,UUID,TYPE,ACTIVE,DEVICE,STATE", "connection", "show"]
        environment: root.env
        onFinished: (code, out, err) => {
            if (!root.live)
                return;
            if (code === 0) {
                root.profiles = NmProfiles.profiles(out, Nmcli.fields);
                root.found = root.profiles.length > 0;
                root.state = "ready";
                return;
            }
            const f = root.fail("show", code, err);
            if (!root.gone(f))
                root.state = "unknown";
        }
    }

    Job {
        id: upJob

        environment: root.env
        onFinished: (code, out, err) => root.ended("up", code, err)
    }

    Job {
        id: downJob

        environment: root.env
        onFinished: (code, out, err) => root.ended("down", code, err)
    }

    // Runs beside the up (exit 10: it wasn't active)
    Job {
        id: cancelJob

        environment: root.env
        onFinished: (code, out, err) => {
            if (code !== 0 && code !== 10)
                root.fail("down", code, err);
            if (root.shown)
                root.list();
        }
    }

    Supervised {
        command: ["nmcli", "monitor"]
        environment: root.env
        wanted: root.shown
        backoff: [1000, 5000, 30000]
        resetAfter: 60000
        onLine: debounce.restart()
        onFailedStart: root.gone({
            kind: "missing",
            text: Exit.notFound("nmcli", "").text
        })
    }

    Timer {
        id: debounce

        interval: 300
        onTriggered: if (root.shown)
            root.list()
    }

    Timer {
        interval: root.viewing ? 30000 : 60000
        repeat: true
        triggeredOnStart: true
        running: root.shown
        onTriggered: root.list()
    }
}

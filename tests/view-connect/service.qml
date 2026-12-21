// tests/view-connect: the Connect services under a fake nmcli (test.sh:
// nmcli.sh as nmcli on PATH; it logs its argv to $FAKE/calls.log and acts
// on $FAKE/up.plan): one attempt at a time (a second join clears the first's
// result), Cancel as `connection down` (a join's, a network's, a VPN
// profile's: no failure after it), a missing tool as Missing's text.
import QtQuick
import Quickshell

import qs.services
import qs.testlib
import qs.modules.network
import qs.modules.vpn

ShellRoot {
    id: root

    readonly property string fake: Quickshell.env("FAKE") ?? ""
    // The secret typed for the joins; test.sh looks for it everywhere after
    readonly property string secret: Quickshell.env("SECRET") ?? ""

    function join(ssid: string): bool {
        return Network.join({
            ssid: ssid,
            hidden: false,
            security: "psk",
            password: root.secret,
            eap: "peap",
            phase2: "mschapv2",
            identity: "",
            anonymousIdentity: "",
            ca: "system",
            caPath: "",
            domain: ""
        });
    }

    Runner {
        id: t

        property var h: null
        // The cancelled join's profile
        property string before: ""

        // up.plan: what the next `connection up` does (ok, fail, hang)
        function plan(what: string): var {
            h = run(`printf %s ${what} > "${root.fake}/up.plan"`);
            return waitFor(() => t.h.done, 3000, "the plan");
        }

        // calls.log read anew into `calls` (its lines)
        function readCalls(): var {
            h = run(`cat "${root.fake}/calls.log" 2>/dev/null`);
            return waitFor(() => t.h.done, 3000, "calls.log");
        }

        function lines(): var {
            return h.out.split("\n").filter(l => l !== "");
        }

        prefix: "view-connect service: "
        steps: [
            () => waitFor(() => Tools.checked, 10000, "the tool look-up"),
            () => {
                ok("nmcli is there", Network.nmcliAvailable);
                Vpn.viewing = true;
                return plan("fail");
            },
            // The first join fails
            () => {
                ok("a join starts", root.join("First"));
                return waitFor(() => !Network.joinBusy && Network.joinError !== "", 10000, "the first join's failure");
            },
            () => {
                ok("the first join's error shows", Network.joinError !== "", Network.joinError);
                return plan("hang");
            },
            // One attempt at a time: the second join clears the first's
            // result as it starts
            () => {
                ok("a second join starts", root.join("Second"));
                check("the first join's error is gone", Network.joinError, "");
                check("no failed network", Network.failedName, "");
                check("the second join is the one", Network.joinName, "Second");
                ok("a join while one runs waits", !root.join("Third") && Network.joinName === "Second", Network.joinName);
                return waitFor(() => Network.joinStage === "up", 10000, "the second join's up");
            },
            () => hold(300),
            // Cancel: `connection down` of the join's profile
            () => {
                t.before = Network.joinUuid;
                Network.cancelJoin();
                return waitFor(() => !Network.joinBusy, 10000, "the cancelled join's end");
            },
            () => hold(500),
            () => readCalls(),
            () => {
                const l = lines();
                ok("cancel: connection down of the join's profile", l.some(c => c === `connection down uuid ${t.before}`), l.join(" | "));
                check("cancel: no error after it", Network.joinError, "");
                // A network that connects through Quickshell: its profiles
                Network.cancel({
                    name: "Cafe",
                    nmSettings: [
                        {
                            uuid: "u-cafe"
                        }
                    ],
                    state: 0
                });
                return hold(500);
            },
            () => readCalls(),
            () => {
                const l = lines();
                ok("cancel: connection down of a network's profile", l.some(c => c === "connection down uuid u-cafe"), l.join(" | "));
                return plan("hang");
            },
            // A VPN profile that connects: Cancel, and no failure after it
            () => waitFor(() => (Vpn.source("nm")?.rows ?? []).length > 0, 10000, "the VPN profiles"),
            () => {
                Vpn.pick("nm", "u-office");
                return waitFor(() => Vpn.row("nm", "u-office")?.connecting ?? false, 10000, "the profile connecting");
            },
            () => {
                ok("vpn: the source can cancel", Vpn.source("nm").canCancel);
                Vpn.cancel("nm", "u-office");
                return waitFor(() => !(Vpn.row("nm", "u-office")?.connecting ?? true), 15000, "the profile's up to end");
            },
            () => hold(500),
            () => readCalls(),
            () => {
                const l = lines();
                ok("vpn: connection down of the profile", l.some(c => c === "--wait 30 connection down uuid u-office"), l.join(" | "));
                const r = Vpn.row("nm", "u-office");
                ok("vpn: no failure after a cancel", r !== null && !r.error, JSON.stringify(r));
                check("vpn: no title of a connection", Vpn.title, "VPN disconnected");
                // The command source's status command isn't there: Missing's
                // text
                const c = Vpn.source("command");
                check("missing: the command's tool", c?.missing ?? null, {
                    text: "myvpn-status not found",
                    reason: "The VPN's state needs it (vpn.command.status)"
                });
                // No secret on argv
                ok("the secret is on no argv", !l.some(c => c.includes(root.secret)));
            }
        ]
    }
}

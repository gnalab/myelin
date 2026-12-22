//@ pragma StateDir $BASE/myelin
// tests/view-connect "service" phase, under the fake nmcli. Also the
// attempt on a network (begin/finish) with stand-in networks: Cancel ends it
// at once, also when the down is refused or there is no profile yet; a try
// again on the same network downs nothing; A then B downs A only. A join's
// profile UUID comes from the kernel, a new one each time.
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

    // A WifiNetwork as Network's attempt reads it
    component Net: QtObject {
        property string name
        property var nmSettings: []
        property int state: -1
        property bool connected: false
        property bool stateChanging: false

        signal connectionFailed
    }

    // Its `connection down` is refused (the fake nmcli)
    Net {
        id: refused

        name: "Refused"
        nmSettings: [
            {
                uuid: "u-refused",
                forget: () => {}
            }
        ]
    }

    // No profile yet
    Net {
        id: fresh

        name: "Fresh"
    }

    Net {
        id: netA

        name: "Alpha"
        nmSettings: [
            {
                uuid: "u-alpha",
                forget: () => {}
            }
        ]
    }

    Net {
        id: netB

        name: "Beta"
        nmSettings: [
            {
                uuid: "u-beta",
                forget: () => {}
            }
        ]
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
                const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
                ok("the join's profile has a random UUID", uuid.test(t.before), t.before);
                const [a, b] = [Network.newUuid(), Network.newUuid()];
                ok("newUuid: a new one each call", uuid.test(a) && uuid.test(b) && a !== b && a !== t.before, `${a} ${b}`);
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
                // An attempt whose down is refused (polkit): Cancel ends it
                // at once, with no failure
                Network.begin(refused, false);
                ok("attempt: busy with it", Network.busyWith(refused));
                Network.cancel(refused);
                ok("attempt: a cancel ends it at once", Network.attempt === null);
                ok("attempt: not busy after the cancel", !Network.busyWith(refused));
                check("attempt: no failure after the cancel", Network.failedName, "");
                return hold(500);
            },
            () => readCalls(),
            () => {
                const l = lines();
                ok("attempt: the refused down ran", l.some(c => c === "connection down uuid u-refused"), l.join(" | "));
                ok("attempt: still ended after the refusal", Network.attempt === null);
                check("attempt: no failure after the refusal", Network.failedName, "");
                // No profile yet: nothing to down, the attempt ends all the
                // same
                Network.begin(fresh, false);
                Network.cancel(fresh);
                ok("attempt: a cancel without a profile ends it", Network.attempt === null);
                check("attempt: no failure without a profile", Network.failedName, "");
                // The same network tried again (a key retyped): it goes on
                Network.begin(netA, false);
                Network.begin(netA, true);
                ok("retry: the attempt goes on", Network.attempt === netA);
                return hold(500);
            },
            () => readCalls(),
            () => {
                const l = lines();
                ok("retry: no down of its own profile", !l.some(c => c === "connection down uuid u-alpha"), l.join(" | "));
                check("retry: no failure", Network.failedName, "");
                // A then B: A's profile goes down, B is the attempt, A's end
                // is no failure
                Network.begin(netB, false);
                ok("a then b: b is the attempt", Network.attempt === netB);
                check("a then b: no failure of a", Network.failedName, "");
                return hold(500);
            },
            () => readCalls(),
            () => {
                const l = lines();
                ok("a then b: a's profile goes down", l.some(c => c === "connection down uuid u-alpha"), l.join(" | "));
                ok("a then b: b's does not", !l.some(c => c === "connection down uuid u-beta"), l.join(" | "));
                // B's own failure counts
                Network.finish(false);
                check("a then b: b's failure shows", Network.failedName, "Beta");
                Network.clearResult();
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

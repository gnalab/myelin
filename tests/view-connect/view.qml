import qs.controls
import qs.patterns
import qs.widgets

    // tests/view-connect: the Connect views (network, vpn, server) in the
    // gallery (cut into the gallery shell by test.sh; `root`, `body`,
    // `pointer` and `screen` are the gallery's)
    GalleryRunner {
        id: t

        // Measures taken in one step, read in the next
        property var before: ({})

        prefix: "view-connect: "
        gallery: root
        body: body

        // The visible ItemRow titled `title` under `under`
        function row(under: var, title: string): var {
            return pieces(under, ItemRow).find(r => r.visible && r.title === title) ?? null;
        }

        // The ItemRows under `under` that the pointer is on
        function hovered(under: var): var {
            return pieces(under, ItemRow).filter(r => r.visible && r.hovered);
        }

        function moveOnto(item: var): void {
            pointer.mouseMove(item, item.width / 2, item.height / 2);
        }

        function clickOn(item: var): void {
            pointer.mouseClick(item, item.width / 2, item.height / 2);
        }

        steps: [
            // An action row opens its Box in place, under the list; the
            // list keeps its room
            () => scene("network/default"),
            () => {
                const w = find(panel("network"), "wifi");
                const list = pieces(w, ScrollBox).find(s => s.visible);
                const other = row(w, "Other network");
                ok("action: Other network is an action row", other !== null && other.action, other?.action);
                before = {
                    room: list.height,
                    top: list.mapToItem(w, 0, 0).y
                };
                clickOn(other);
                return waitFor(() => w.otherOpen, 3000, "Other network's box");
            },
            () => {
                const w = find(panel("network"), "wifi");
                const list = pieces(w, ScrollBox).find(s => s.visible);
                const box = pieces(w, Box).find(b => b.visible && b.kind === "open") ?? null;
                ok("action: an open Box shows", box !== null);
                check("action: the box's head is the action row", box ? pieces(box, ItemRow)[0]?.title : null, "Other network");
                ok("action: the action row itself is gone (it is the box's head)", row(w, "Other network") === pieces(box, ItemRow)[0], row(w, "Other network"));
                check("action: the list keeps its room", list.height, before.room);
                check("action: the list stays where it was", list.mapToItem(w, 0, 0).y, before.top);
                ok("action: the box is under the list", box.mapToItem(w, 0, 0).y >= list.mapToItem(w, 0, 0).y + list.height - 0.5, [box.mapToItem(w, 0, 0).y, list.mapToItem(w, 0, 0).y, list.height]);
            },
            // At the maximum the header stays, the body is the one scroll
            // and shows the box from its head
            () => scene("network/default"),
            () => {
                const p = panel("network");
                const w = find(p, "wifi");
                before = {
                    header: p.header.mapToItem(p, 0, 0).y,
                    home: row(w, "Home").mapToItem(p, 0, 0).y
                };
                p.openJoin("");
                p.joinSecurity = "eap";
                return waitFor(() => p.atMax && w.unfolded, 3000, "the panel at its maximum");
            },
            () => hold(400),
            () => {
                const p = panel("network");
                const w = find(p, "wifi");
                const box = pieces(w, Box).find(b => b.visible && b.kind === "open");
                const head = pieces(box, ItemRow)[0];
                ok("max: the panel at its maximum", p.atMax && p.implicitHeight === Theme.panelMaxHeight, [p.atMax, p.implicitHeight]);
                check("max: the header stays where it was", p.header.mapToItem(p, 0, 0).y, before.header);
                ok("max: the body is the one scroll", p.bodyScroll.scrolls, p.bodyScroll.contentHeight);
                check("max: nothing above the box moved", row(w, "Home").mapToItem(p, 0, 0).y, before.home);
                check("max: the body not scrolled", p.bodyScroll.contentY, 0);
                ok("max: the box's head in view", inView(p.bodyScroll.flick, head), head.mapToItem(p.bodyScroll.flick, 0, 0).y);
            },
            // Pair new device pushing the panel to its maximum: the paired rows stay put, the box opens below
            () => scene("network/bluetooth", {
                    settings: { island: { scale: 1.3 } },
                    world: { bluetooth: { searching: false, visible: true, devices: [{ name: "WH-1000XM4", icon: "audio-headset", connected: true, paired: true, battery: 0.8 }, { name: "MX Master 3", icon: "input-mouse", paired: true }, { name: "Pixel 8", icon: "phone", paired: true }, { name: "JBL Flip 6", icon: "audio-card" }, { name: "Tile Mate" }, { name: "Canon EOS R8", icon: "camera-photo" }, { name: "Galaxy S24", icon: "phone" }, { name: "Keychron K3", icon: "input-keyboard" }] } }
                }),
            () => hold(400),
            () => {
                const p = panel("network");
                const pair = row(p, "Pair new device");
                before = {
                    first: row(p, "WH-1000XM4").mapToItem(p, 0, 0).y,
                    pair: pair.mapToItem(p, 0, 0).y
                };
                pointer.mouseClick(pair, pair.width / 2, pair.height / 2);
                return waitFor(() => p.atMax, 3000, "pair: the panel at its maximum");
            },
            () => hold(700),
            () => {
                const p = panel("network");
                const box = pieces(p, Box).find(b => b.visible && b.kind === "open") ?? null;
                ok("pair: the box opens", box !== null);
                check("pair: the paired rows stay put", row(p, "WH-1000XM4").mapToItem(p, 0, 0).y, before.first);
                const head = box ? pieces(box, ItemRow)[0] : null;
                ok("pair: the box's head where the row was, or under it", head && head.mapToItem(p, 0, 0).y >= before.pair - 0.5, [head?.mapToItem(p, 0, 0).y, before.pair]);
            },
            // A source's missing tool: Missing, its line in the body role
            // and what it costs in the secondary one
            () => scene("vpn/missing"),
            () => {
                const p = panel("vpn");
                const m = pieces(p, Missing).find(x => x.visible) ?? null;
                ok("missing: Missing shows", m !== null);
                const labels = pieces(m, Label).filter(l => l.visible && l.text !== "");
                check("missing: its line", labels.filter(l => l.role === "body").map(l => l.text), ["myvpn-status not found"]);
                check("missing: what it costs", labels.filter(l => l.role === "secondary").map(l => l.text), ["The VPN's state needs it (vpn.command.status)"]);
                check("missing: no switch", pieces(p.header, Switch).filter(s => s.visible).length, 0);
            },
            // Read-only rows don't light under the pointer: a server's
            // services, the wired row, the kill switch, a pairing request
            () => scene("server/default"),
            () => {
                const r = row(panel("server"), "metrics");
                moveOnto(r);
                return waitFor(() => r.hovered, 2000, "the pointer on a service");
            },
            () => {
                const r = row(panel("server"), "metrics");
                ok("read-only: a service doesn't light", r.hovered && !r.hoverShown, [r.hovered, r.hoverShown]);
            },
            () => scene("network/wired"),
            () => {
                const r = row(panel("network").header, "Wired");
                moveOnto(r);
                return waitFor(() => r.hovered, 2000, "the pointer on the wired row");
            },
            () => {
                const r = row(panel("network").header, "Wired");
                ok("read-only: the wired row doesn't light", r.hovered && !r.hoverShown, [r.hovered, r.hoverShown]);
            },
            () => scene("vpn/connected"),
            () => {
                const r = row(panel("vpn"), "Kill switch");
                moveOnto(r);
                return waitFor(() => r.hovered, 2000, "the pointer on the kill switch");
            },
            () => {
                const r = row(panel("vpn"), "Kill switch");
                ok("read-only: the kill switch row doesn't light", r.hovered && !r.hoverShown, [r.hovered, r.hoverShown]);
            },
            () => scene("network/pair-confirm"),
            () => {
                const r = row(panel("network"), "Pixel 8 wants to pair");
                moveOnto(r);
                return waitFor(() => r.hovered, 2000, "the pointer on the request");
            },
            () => {
                const r = row(panel("network"), "Pixel 8 wants to pair");
                ok("read-only: a pairing request doesn't light", r.hovered && !r.hoverShown, [r.hovered, r.hoverShown]);
                check("pair: the code as its second line", r.subtitle, "Code 482 913");
            },
            // ... and a row with a click still does
            () => scene("network/default"),
            () => {
                const r = row(find(panel("network"), "wifi"), "Home-5G");
                moveOnto(r);
                return waitFor(() => r.hovered, 2000, "the pointer on a network");
            },
            () => {
                const r = row(find(panel("network"), "wifi"), "Home-5G");
                ok("clickable: a network lights", r.hoverShown);
            }
        ]
    }

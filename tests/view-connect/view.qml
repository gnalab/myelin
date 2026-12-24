import qs.ui.controls
import qs.ui.patterns
import qs.ui.widgets
import qs.modules.network

// tests/view-connect, cut into the gallery shell (`root`, `body`, `pointer`, `screen` are the gallery's)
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

    // The network panel's Wi-Fi/Bluetooth segment labelled `label`
    function segment(label: string): var {
        return pieces(pieces(panel("network"), Segmented)[0], Item).find(i => i.label === label) ?? null;
    }

    function moveOnto(item: var): void {
        pointer.mouseMove(item, item.width / 2, item.height / 2);
    }

    function clickOn(item: var): void {
        pointer.mouseClick(item, item.width / 2, item.height / 2);
    }

    // A NetworkManager VPN source of `count` profiles (ids p0, p1, ...); `asking`: the index of
    // the one asking for a password (-1: none)
    function nmSource(count: int, asking: int): var {
        const rows = [];
        for (let i = 0; i < count; i++)
            rows.push({
                id: "p" + i,
                name: "Profile " + i,
                detail: "VPN",
                asks: i === asking ? [
                    {
                        id: "vpn.secrets.password",
                        label: "Password"
                    }
                ] : []
            });
        return {
            kind: "nm",
            title: "NetworkManager",
            listTitle: "Profiles",
            rowButtons: true,
            canToggle: false,
            rows: rows
        };
    }

    function serverSource(count: int): var {
        const rows = [];
        for (let i = 0; i < count; i++)
            rows.push({
                name: "Server " + i,
                detail: i + " ms"
            });
        return {
            kind: "command",
            title: "Command",
            rows: rows
        };
    }

    function vpnWorld(sources: var): var {
        return {
            vpn: {
                sources: sources
            }
        };
    }

    // Where a row's lead (a glyph or a dot) and its title stand in `p`
    function marks(r: var, p: var): var {
        const lead = r ? pieces(r, Item).find(x => x.visible && (x.objectName === "glyph" || x instanceof StatusDot)) ?? null : null;
        const title = r ? pieces(r, Label).find(x => x.visible && x.text === r.title) ?? null : null;
        return [lead, title].map(x => x ? [x.mapToItem(p, 0, 0).x, x.mapToItem(p, 0, 0).y] : null);
    }

    // The VPN rows' ItemRows (a box's head for an asking one), top to bottom
    function vpnRows(list: var): var {
        return pieces(list, ItemRow).filter(r => r.visible).sort((a, b) => a.mapToItem(list, 0, 0).y - b.mapToItem(list, 0, 0).y);
    }

    function askField(): var {
        return pieces(panel("vpn"), FormField).find(f => f.visible && f.activeFocus) ?? null;
    }

    // `count` networks asking for a key, "Net 0" strongest
    function nets(count: int): var {
        return Array.from({
            length: count
        }, (_, i) => ({
                    name: "Net " + i,
                    signal: 1 - i / (2 * count),
                    security: "wpa2"
                }));
    }

    // The Wi-Fi list, its open box (null: none shown) and the focused text field under the panel
    function wifiList(): var {
        return pieces(find(panel("network"), "wifi"), ListBox).find(l => l.visible) ?? null;
    }

    function openBox(under: var): var {
        return pieces(under, Box).find(b => b.visible && b.kind === "open") ?? null;
    }

    function typing(): var {
        return pieces(panel("network"), TextInput).find(i => i.activeFocus) ?? null;
    }

    // A box's height by the Box rule: its head row, rowGap, its body's one item, a row's inset
    function boxRule(box: var): real {
        const head = pieces(box, ItemRow)[0];
        const body = head.parent.parent.children[1];
        return head.height + Theme.rowGap + body.height + Theme.rowInset;
    }

    steps: [
        // A hovered network vanishing (Quickshell deletes it before its row goes): its row reads no null, the
        // list still hovers and clicks after a switch to Bluetooth and back
        () => scene("network/default"), () => {
            check("tabs: alone on the header's line, the form size", pieces(panel("network"), Segmented)[0]?.height, Theme.formHeight);
            Network.makeLive();
            return hold(300);
        }, () => {
            moveOnto(row(find(panel("network"), "wifi"), "Cafe Lumen"));
            return hold(100);
        }, () => {
            Network.vanish("Cafe Lumen");
            return hold(300);
        }, () => {
            check("vanish: the row is gone", row(find(panel("network"), "wifi"), "Cafe Lumen"), null);
            clickOn(segment("Bluetooth"));
            return hold(300);
        }, () => {
            clickOn(segment("Wi-Fi"));
            return hold(300);
        }, () => {
            const w = find(panel("network"), "wifi");
            moveOnto(row(w, "Home"));
            return hold(100);
        }, () => {
            ok("vanish: a row hovers again", row(find(panel("network"), "wifi"), "Home")?.hovered === true, "");
        },
        // A source with no rows: an EmptyState two of its rows tall
        () => scene("vpn/nm-empty"), () => {
            const e = pieces(panel("vpn"), EmptyState).find(x => x.visible) ?? null;
            check("vpn empty: the source's empty text", e?.text, "No VPN profiles");
            check("vpn empty: two of its rows tall", e ? e.implicitHeight - e.extra : null, 2 * Theme.rowHeightTall + Theme.rowGap);
        },
        // An action row opens its Box under the list; the list keeps its room
        () => scene("network/default"), () => {
            const w = find(panel("network"), "wifi");
            const list = pieces(w, ListBox).find(s => s.visible);
            const other = row(w, "Other network");
            ok("action: Other network is an action row", other !== null && other.action, other?.action);
            // A list of two-line rows: each two lines high; the row after it one line
            const rows = pieces(list, ItemRow).filter(r => r.visible);
            check("rows: every Wi-Fi row two lines high", rows.map(r => r.height).filter(h => h !== Theme.rowHeightTall), []);
            check("rows: Other network one line high", other.height, Theme.rowHeight);
            before = {
                room: list.height,
                top: list.mapToItem(w, 0, 0).y,
                marks: marks(other, w)
            };
            clickOn(other);
            return waitFor(() => w.otherOpen, 3000, "Other network's box");
        }, () => {
            const w = find(panel("network"), "wifi");
            const list = pieces(w, ListBox).find(s => s.visible);
            const box = pieces(w, Box).find(b => b.visible && b.kind === "open") ?? null;
            ok("action: an open Box shows", box !== null);
            check("action: the box's head is the action row", box ? pieces(box, ItemRow)[0]?.title : null, "Other network");
            ok("action: the action row itself is gone (it is the box's head)", row(w, "Other network") === pieces(box, ItemRow)[0], row(w, "Other network"));
            check("action: the box's head row where the row was, glyph and text", marks(pieces(box, ItemRow)[0], w), before.marks);
            check("action: the list keeps its room", list.height, before.room);
            check("action: the list stays where it was", list.mapToItem(w, 0, 0).y, before.top);
            ok("action: the box is under the list", box.mapToItem(w, 0, 0).y >= list.mapToItem(w, 0, 0).y + list.height - 0.5, [box.mapToItem(w, 0, 0).y, list.mapToItem(w, 0, 0).y, list.height]);
            // The box's form: its lines and action line are rows, rowGap apart and under the head row; the box's
            // padding under the last; the buttons end at the row inset
            const y = x => Math.round(x.mapToItem(box, 0, 0).y);
            const head = pieces(box, ItemRow)[0];
            const lines = [head].concat(pieces(box, FormRow), pieces(box, FormActions)).filter(l => l.visible).sort((a, b) => y(a) - y(b));
            ok("form: a head, lines and an action line", lines.length >= 3 && lines[lines.length - 1] instanceof FormActions, lines.length);
            check("form: each line a row", lines.slice(1).map(l => l.height).filter(h => h !== Theme.rowHeight), []);
            check("form: labels at the row inset", pieces(box, FormRow).filter(l => l.visible).map(l => Math.round(pieces(l, Label)[0].mapToItem(l, 0, 0).x)).filter(x => x !== Theme.rowPadding), []);
            // Every line's first item starts in the field column, also one that doesn't fill (the Security choice)
            check("form: items start in the field column", pieces(box, FormRow).filter(l => l.visible).map(l => Math.round(pieces(l, Label)[0].parent.children[1].mapToItem(l, 0, 0).x)).filter(x => x !== Theme.rowPadding + Theme.formLabelWidth + Theme.rowPadding), []);
            check("form: rowGap apart", lines.slice(1).map((l, i) => y(l) - y(lines[i]) - Math.round(lines[i].height)).filter(g => g !== Theme.rowGap), []);
            const last = lines[lines.length - 1];
            check("form: a row's inset under the action line", Math.round(box.height) - y(last) - Math.round(last.height), Theme.rowInset);
            const buttons = pieces(last, Button).filter(b => b.visible);
            ok("form: the buttons end at the row inset, centred in the line", buttons.length > 0 && Math.round(buttons[buttons.length - 1].mapToItem(last, 0, 0).x + buttons[buttons.length - 1].width) === Math.round(last.width) - Theme.rowPadding && Math.abs(buttons[0].mapToItem(last, 0, 0).y + buttons[0].height / 2 - last.height / 2) < 1, buttons.map(b => [b.mapToItem(last, 0, 0).x + b.width, b.mapToItem(last, 0, 0).y, b.height, last.width, last.height]));
        },
        // At the maximum the header, the Wi-Fi list and the rows above the box stay; the body scrolls
        () => scene("network/default"), () => {
            const p = panel("network");
            const w = find(p, "wifi");
            const list = pieces(w, ListBox).find(s => s.visible);
            before = {
                header: p.header.mapToItem(p, 0, 0).y,
                home: row(w, "Home").mapToItem(p, 0, 0).y,
                list: list.height
            };
            check("room: the list's room is the panel's level", list.room, p.listRoom);
            p.openJoin("");
            p.joinSecurity = "eap";
            return waitFor(() => p.atMax && p.bodyScroll.scrolls, 3000, "the panel at its maximum");
        }, () => hold(400), () => {
            const p = panel("network");
            const w = find(p, "wifi");
            const list = pieces(w, ListBox).find(s => s.visible);
            const box = pieces(w, Box).find(b => b.visible && b.kind === "open");
            const head = pieces(box, ItemRow)[0];
            ok("max: the panel at its maximum", p.atMax && p.implicitHeight === Theme.panelMaxHeight, [p.atMax, p.implicitHeight]);
            check("max: the header stays where it was", p.header.mapToItem(p, 0, 0).y, before.header);
            ok("max: the body scrolls the rest", p.bodyScroll.scrolls, p.bodyScroll.contentHeight);
            check("max: the list keeps its height", list.height, before.list);
            check("max: nothing above the box moved", row(w, "Home").mapToItem(p, 0, 0).y, before.home);
            check("max: the body not scrolled", p.bodyScroll.contentY, 0);
            ok("max: the box's head in view", inView(p.bodyScroll.flick, head), head.mapToItem(p.bodyScroll.flick, 0, 0).y);
        },
        // An 802.1X network's box opens at its row; the rows above stay
        () => scene("network/default"), () => {
            const p = panel("network");
            const w = find(p, "wifi");
            before = {
                home: row(w, "Home").mapToItem(p, 0, 0).y,
                room: p.listRoom
            };
            p.openJoin("Campus");
            return waitFor(() => w.rowBoxOpen, 3000, "Campus's box");
        }, () => hold(400), () => {
            const p = panel("network");
            const w = find(p, "wifi");
            const list = pieces(w, ListBox).find(s => s.visible);
            const box = pieces(w, Box).find(b => b.visible && b.kind === "open");
            const head = pieces(box, ItemRow)[0];
            check("eap: nothing above the box moved", row(w, "Home").mapToItem(p, 0, 0).y, before.home);
            check("eap: the list's room stays", [p.listRoom, list.room], [before.room, before.room]);
            ok("eap: the list within its room", list.height <= before.room + 0.5, [list.height, before.room]);
            ok("eap: the box's head in the list's view", inView(list, head), head.mapToItem(list, 0, 0).y);
        },
        // Networks a scan adds while Other network is open move nothing above the box
        () => scene("network/many"), () => {
            const p = panel("network");
            p.openJoin("");
            return waitFor(() => find(p, "wifi").otherOpen, 3000, "Other network's box");
        }, () => hold(400), () => {
            const p = panel("network");
            const w = find(p, "wifi");
            const list = pieces(w, ListBox).find(s => s.visible);
            const head = row(w, "Other network");
            ok("scan: the list at its room", list.scrolls, list.contentHeight);
            before = {
                list: list.height,
                top: list.mapToItem(p, 0, 0).y,
                head: head.mapToItem(p, 0, 0).y,
                room: p.listRoom
            };
            const net = Fixture.world.network;
            Fixture.apply(Object.assign({}, Fixture.world, {
                network: Object.assign({}, net, {
                    networks: net.networks.concat([1, 2, 3].map(i => ({
                                name: `New ${i}`,
                                signal: 0.9,
                                security: "wpa2"
                            })))
                })
            }));
            return waitFor(() => find(p, "wifi").shownNetworks.length === net.networks.length + 3, 3000, "three more networks");
        }, () => hold(400), () => {
            const p = panel("network");
            const w = find(p, "wifi");
            const list = pieces(w, ListBox).find(s => s.visible);
            check("scan: the list keeps its height", list.height, before.list);
            check("scan: the list stays where it was", list.mapToItem(p, 0, 0).y, before.top);
            check("scan: the box's head stays", row(w, "Other network").mapToItem(p, 0, 0).y, before.head);
            // Rooms measured again while the box shows: the box counts as the row it opened from
            p.remeasureAll();
        }, () => hold(400), () => {
            check("remeasure: the list's room as at rest", panel("network").listRoom, before.room);
        },
        // A row cut at the list's end opens its box with its head shown
        () => scene("network/many"), () => {
            const p = panel("network");
            const list = pieces(find(p, "wifi"), ListBox).find(s => s.visible);
            const cut = pieces(list, ItemRow).find(r => r.visible && r.mapToItem(list, 0, 0).y < list.height && r.mapToItem(list, 0, 0).y + r.height > list.height + 0.5) ?? null;
            ok("cut: a row cut at the list's end", cut !== null);
            p.toggleDetails(cut.title);
            return waitFor(() => find(p, "wifi").rowBoxOpen, 3000, "the cut row's box");
        }, () => hold(400), () => {
            const p = panel("network");
            const w = find(p, "wifi");
            const list = pieces(w, ListBox).find(s => s.visible);
            const box = pieces(w, Box).find(b => b.visible && b.kind === "open");
            const head = pieces(box, ItemRow)[0];
            ok("cut: the box's head in the list's view", inView(list, head), head.mapToItem(list, 0, 0).y);
        },
        // Both scroll: the list's bar inside its right edge, the body's in the lane
        () => scene("network/other-eap", {
                settings: {
                    island: {
                        scale: 1.5
                    }
                },
                use: ["manyNetworks"]
            }), () => hold(400), () => {
            const p = panel("network");
            const list = pieces(find(p, "wifi"), ListBox).find(s => s.visible);
            const lanes = pieces(p, ScrollLane);
            const lb = lanes.find(b => b.flick === list) ?? null, bb = lanes.find(b => b.flick === p.bodyScroll.flick) ?? null;
            ok("lanes: the list and the body scroll", list.scrolls && p.bodyScroll.scrolls, [list.scrolls, p.bodyScroll.scrolls]);
            ok("lanes: both bars show", lb?.visible && bb?.visible, [lb?.visible, bb?.visible]);
            const lx = lb ? lb.mapToItem(list, 0, 0).x : -1;
            ok("lanes: the list's bar inside its right edge", lx >= 0 && lx + lb.width <= list.width + 0.5, [lx, list.width]);
            ok("lanes: the body's bar right of the list", bb && bb.mapToItem(p, 0, 0).x >= list.mapToItem(p, 0, 0).x + list.width - 0.5, bb?.mapToItem(p, 0, 0).x);
        },
        // An empty list as tall as two of its rows: No devices as tall as two Wi-Fi networks or two devices
        () => scene("network/few"), () => hold(300), () => {
            before = {
                few: panel("network").naturalHeight
            };
            return scene("network/bluetooth-few");
        }, () => hold(300), () => {
            before.devices = panel("network").naturalHeight;
            return scene("network/bluetooth-none");
        }, () => hold(300), () => {
            const h = panel("network").naturalHeight;
            check("empty: No devices as tall as two networks", h, before.few);
            check("empty: No devices as tall as two devices", h, before.devices);
        },
        // Nothing paired: "No devices" and its room stay, the box opens where the row was
        () => scene("network/bluetooth-none", {
                settings: {
                    island: {
                        minHeight: 400
                    }
                }
            }), () => hold(300), () => {
            const p = panel("network");
            const pair = row(p, "Pair new device");
            before = {
                pair: pair.mapToItem(p, 0, 0).y,
                pairMarks: marks(pair, p),
                empty: pieces(p, EmptyState).find(e => e.visible)?.mapToItem(p, 0, 0).y
            };
            pointer.mouseClick(pair, pair.width / 2, pair.height / 2);
            return hold(700);
        }, () => {
            const p = panel("network");
            const box = pieces(p, Box).find(b => b.visible && b.kind === "open") ?? null;
            ok("pair-none: the box opens", box !== null);
            const empty = pieces(p, EmptyState).find(e => e.visible) ?? null;
            ok("pair-none: No devices stays", empty !== null);
            check("pair-none: No devices stays put", empty?.mapToItem(p, 0, 0).y, before.empty);
            const head = box ? pieces(box, ItemRow)[0] : null;
            const y = head ? head.mapToItem(p, 0, 0).y : -1;
            check("pair-none: the box's head where the row was", y, before.pair);
            check("pair-none: its glyph and text where the row's were", marks(head, p), before.pairMarks);
            check("pair-none: an action row, one line, no second line", [head?.height, head?.subtitle], [Theme.rowHeight, ""]);
        },
        // Pair new device at the panel's maximum: the paired list and its rows stay, the box opens below
        () => {
            before = {
                world: {
                    bluetooth: {
                        searching: false,
                        visible: true,
                        devices: [
                            {
                                name: "WH-1000XM4",
                                icon: "audio-headset",
                                connected: true,
                                paired: true,
                                battery: 0.8
                            },
                            {
                                name: "MX Master 3",
                                icon: "input-mouse",
                                paired: true
                            },
                            {
                                name: "Pixel 8",
                                icon: "phone",
                                paired: true
                            },
                            {
                                name: "JBL Flip 6",
                                icon: "audio-card"
                            },
                            {
                                name: "Tile Mate"
                            },
                            {
                                name: "Canon EOS R8",
                                icon: "camera-photo"
                            },
                            {
                                name: "Galaxy S24",
                                icon: "phone"
                            },
                            {
                                name: "Keychron K3",
                                icon: "input-keyboard"
                            }
                        ]
                    }
                }
            };
            return scene("network/bluetooth", {
                settings: {
                    island: {
                        scale: 1.3
                    }
                },
                world: before.world
            });
        }, () => hold(400), () => {
            const p = panel("network");
            const pair = row(p, "Pair new device");
            const paired = pieces(find(p, "bluetooth"), ListBox).find(s => s.visible);
            before = {
                world: before.world,
                first: row(p, "WH-1000XM4").mapToItem(p, 0, 0).y,
                pair: pair.mapToItem(p, 0, 0).y,
                paired: paired.height
            };
            pointer.mouseClick(pair, pair.width / 2, pair.height / 2);
            return waitFor(() => p.atMax, 3000, "pair: the panel at its maximum");
        }, () => hold(700), () => {
            const p = panel("network");
            const bt = find(p, "bluetooth");
            const box = pieces(p, Box).find(b => b.visible && b.kind === "open") ?? null;
            const lists = pieces(bt, ListBox).filter(s => s.visible);
            ok("pair: the box opens", box !== null);
            check("pair: the paired rows stay put", row(p, "WH-1000XM4").mapToItem(p, 0, 0).y, before.first);
            check("pair: the paired list keeps its height", lists[0]?.height, before.paired);
            const head = box ? pieces(box, ItemRow)[0] : null;
            ok("pair: the box's head where the row was, or under it", head && head.mapToItem(p, 0, 0).y >= before.pair - 0.5, [head?.mapToItem(p, 0, 0).y, before.pair]);
            check("pair: the found devices' list has the paired one's room", lists[1]?.room, lists[0]?.room);
            before.head = head.mapToItem(p, 0, 0).y;
            before.found = lists[1].height;
            const devices = before.world.bluetooth.devices.concat([
                {
                    name: "Pixel Buds",
                    icon: "audio-headset"
                },
                {
                    name: "Garmin",
                    icon: "phone"
                }
            ]);
            Fixture.apply({
                bluetooth: Object.assign({}, before.world.bluetooth, {
                    searching: true,
                    devices: devices
                })
            });
            return waitFor(() => find(p, "bluetooth").nearbyDevices.length === 7, 3000, "two more devices found");
        }, () => hold(400), () => {
            const p = panel("network");
            const bt = find(p, "bluetooth");
            const box = pieces(p, Box).find(b => b.visible && b.kind === "open") ?? null;
            const lists = pieces(bt, ListBox).filter(s => s.visible);
            check("search: the paired rows stay put", row(p, "WH-1000XM4").mapToItem(p, 0, 0).y, before.first);
            check("search: the paired list keeps its height", lists[0]?.height, before.paired);
            check("search: the box's head stays", box ? pieces(box, ItemRow)[0].mapToItem(p, 0, 0).y : null, before.head);
            ok("search: the found list grows, within its room", lists[1].height > before.found && lists[1].height <= lists[1].room + 0.5, [lists[1].height, before.found, lists[1].room]);
        },
        // A source's missing tool: Missing, its line in the body role, the cost in the secondary one
        () => scene("vpn/missing"), () => {
            const p = panel("vpn");
            const m = pieces(p, Missing).find(x => x.visible) ?? null;
            ok("missing: Missing shows", m !== null);
            const labels = pieces(m, Label).filter(l => l.visible && l.text !== "");
            check("missing: its line", labels.filter(l => l.role === "body").map(l => l.text), ["myvpn-status not found"]);
            check("missing: what it costs", labels.filter(l => l.role === "secondary").map(l => l.text), ["The VPN's state needs it (vpn.command.status)"]);
            check("missing: no switch", pieces(p.header, Switch).filter(s => s.visible).length, 0);
        },
        // Read-only rows don't light under the pointer
        () => scene("server/default"), () => {
            const r = row(panel("server"), "metrics");
            moveOnto(r);
            return waitFor(() => r.hovered, 2000, "the pointer on a service");
        }, () => {
            const r = row(panel("server"), "metrics");
            ok("read-only: a service doesn't light", r.hovered && !r.hoverShown, [r.hovered, r.hoverShown]);
            const w = pieces(panel("server").header, StateWord).find(x => x.visible) ?? null;
            check("state word: the header's, strong in its tone", [w?.text, w?.role, String(w?.color)], ["reachable", "strong", String(Theme.good)]);
        }, () => scene("server/several"), () => {
            const heads = pieces(panel("server"), Box).filter(b => b.visible).map(b => b.head);
            ok("state word: each server's box head ends on one", heads.length > 1 && heads.every(h => pieces(h, StateWord).filter(x => x.visible && x.role === "strong").length === 1), heads.length);
        }, () => scene("network/wired"), () => {
            const r = row(panel("network").header, "Wired");
            moveOnto(r);
            return waitFor(() => r.hovered, 2000, "the pointer on the wired row");
        }, () => {
            const r = row(panel("network").header, "Wired");
            ok("read-only: the wired row doesn't light", r.hovered && !r.hoverShown, [r.hovered, r.hoverShown]);
        }, () => scene("vpn/connected"), () => {
            check("kill switch: one row", pieces(panel("vpn"), ItemRow).filter(r => r.visible && r.title === "Kill switch").length, 1);
            ok("kill switch: one source's is the header's last part", row(panel("vpn").header, "Kill switch") !== null && panel("vpn").header.parts.slice(-1)[0] === row(panel("vpn"), "Kill switch"), row(panel("vpn"), "Kill switch"));
            const r = row(panel("vpn"), "Kill switch");
            moveOnto(r);
            return waitFor(() => r.hovered, 2000, "the pointer on the kill switch");
        }, () => {
            const r = row(panel("vpn"), "Kill switch");
            ok("read-only: the kill switch row doesn't light", r.hovered && !r.hoverShown, [r.hovered, r.hoverShown]);
        }, () => scene("network/pair-passkey"), () => {
            const r = row(panel("network"), "[TV] Samsung 7 Series (55)");
            moveOnto(r);
            return waitFor(() => r.hovered, 2000, "the pointer on the request at its device's row");
        }, () => {
            const r = row(panel("network"), "[TV] Samsung 7 Series (55)");
            ok("read-only: a pairing request at its device's row, an open box's head, doesn't light", r.hovered && !r.hoverShown && r.boxHead, [r.hovered, r.hoverShown, r.boxHead]);
        }, () => scene("network/pair-confirm"), () => {
            const r = row(panel("network"), "Pixel 8 wants to pair");
            moveOnto(r);
            return waitFor(() => r.hovered, 2000, "the pointer on the request");
        }, () => {
            const r = row(panel("network"), "Pixel 8 wants to pair");
            ok("read-only: a pairing request doesn't light", r.hovered && !r.hoverShown, [r.hovered, r.hoverShown]);
            check("pair: the code as its second line", r.subtitle, "Code 482 913");
            // The request's form: its action line a row, the box's padding under it
            const box = pieces(panel("network"), Box).find(b => b.visible && b.kind === "open") ?? null;
            const actions = box ? pieces(box, FormActions).find(a => a.visible) ?? null : null;
            check("pair: the answers a row, a row's inset under them", actions ? [actions.height, Math.round(box.height - actions.mapToItem(box, 0, 0).y - actions.height)] : null, [Theme.rowHeight, Theme.rowInset]);
            // At the end of the tab's list, as its rows: rowGap under it
            const btList = find(panel("network"), "bluetooth");
            check("pair: the request's box rowGap under the list", box && btList ? Math.round(box.mapToItem(btList, 0, 0).y - btList.height) : null, Theme.rowGap);
            // The answers are the action line's buttons, lineGap apart, the primary last
            const answers = actions ? pieces(actions, Button).filter(b => b.visible) : [];
            check("pair: Reject, Pair as the form's buttons", answers.map(b => [b.text, b.kind, b.place]), [["Reject", "secondary", "form"], ["Pair", "primary", "form"]]);
            check("pair: lineGap apart", answers.length === 2 ? Math.round(answers[1].mapToItem(actions, 0, 0).x - answers[0].mapToItem(actions, answers[0].width, 0).x) : null, Theme.lineGap);
            // Rooms measured while the box shows: the box and its gap as nothing
            before = {
                room: panel("network").listRoom
            };
            const bt = Fixture.world.bluetooth;
            Fixture.apply(Object.assign({}, Fixture.world, {
                bluetooth: Object.assign({}, bt, {
                    request: null
                })
            }));
            return waitFor(() => !panel("network").pairAtEnd, 3000, "the request gone");
        }, () => hold(400), () => {
            check("pair: the rooms as at rest", panel("network").listRoom, before.room);
        },
        // A source's note and its command at the row inset
        () => scene("vpn/tailscale-denied"), () => {
            const p = panel("vpn");
            const n = pieces(p, Note).find(x => x.visible) ?? null;
            const texts = n ? pieces(n, Label).filter(l => l.visible) : [];
            check("note: the note and the command", texts.map(l => l.text), ["Not allowed to change Tailscale", "sudo tailscale set --operator=alex"]);
            check("note: at the row inset", texts.map(l => Math.round(l.mapToItem(n, 0, 0).x)), [Theme.rowPadding, Theme.rowPadding]);
        },
        // ... and a row with a click still does
        () => scene("network/default"), () => {
            const r = row(find(panel("network"), "wifi"), "Home-5G");
            moveOnto(r);
            return waitFor(() => r.hovered, 2000, "the pointer on a network");
        }, () => {
            const r = row(find(panel("network"), "wifi"), "Home-5G");
            ok("clickable: a network lights", r.hoverShown);
            const wifiList = find(panel("network"), "wifi");
            const locks = name => pieces(row(wifiList, name), Icon).filter(i => i.visible && i.name === "lock").length;
            check("wifi: a secured network's row shows the lock, an open one none", [locks("Home-5G"), locks("FreeWifi")], [1, 0]);
        },
        // A VPN password box under one source's list keeps the other list's height
        () => scene("vpn/nm", {
                world: vpnWorld([nmSource(3, -1), serverSource(30)])
            }), () => {
            const lists = pieces(panel("vpn"), ListBox).filter(l => l.visible);
            check("vpn box: two lists", lists.length, 2);
            check("vpn rows: two lines, also with no state", vpnRows(lists[0]).map(r => r.height), Array(3).fill(Theme.rowHeightTall));
            before = {
                height: lists[1]?.height ?? -1,
                marks: marks(vpnRows(lists[0])[2], panel("vpn"))
            };
            Fixture.apply(vpnWorld([nmSource(3, 2), serverSource(30)]));
            return waitFor(() => askField() !== null, 3000, "the password field focused");
        },
        // The panel measures after the layout
        () => hold(300), () => {
            const lists = pieces(panel("vpn"), ListBox).filter(l => l.visible);
            const box = pieces(panel("vpn"), Box).find(b => b.visible && b.kind === "open" && b.opened) ?? null;
            ok("vpn box: the box shows", box !== null);
            check("vpn box: the one asking only", pieces(panel("vpn"), Box).filter(b => b.visible && b.opened).length, 1);
            check("vpn box: its head's glyph and text where the row's were", marks(box ? pieces(box, ItemRow)[0] : null, panel("vpn")), before.marks);
            check("vpn box: the other list keeps its height", lists[1]?.height, before.height);
        },
        // Closed rows are no open box: a list joining at rest shares the room, the body doesn't scroll
        () => scene("vpn/nm", {
                world: vpnWorld([nmSource(30, -1)])
            }), () => hold(300), () => {
            Fixture.apply(vpnWorld([nmSource(30, -1), serverSource(30)]));
            return waitFor(() => pieces(panel("vpn"), ListBox).filter(l => l.visible).length === 2, 3000, "the second list");
        }, () => hold(300), () => {
            const b = panel("vpn").bodyScroll;
            ok("vpn rows: a list joining at rest shares the room", !b.scrolls, [b.contentHeight, b.height]);
        },
        // A state replaces the second line: the rows stay put
        () => scene("vpn/nm", {
                world: vpnWorld([nmSource(3, -1)])
            }), () => {
            const l = pieces(panel("vpn"), ListBox).find(x => x.visible);
            before = {
                marks: vpnRows(l).map(r => marks(r, l))
            };
            const nm = nmSource(3, -1);
            nm.rows[1].connecting = true;
            Fixture.apply(vpnWorld([nm]));
            return waitFor(() => vpnRows(l)[1]?.subtitle === "Connecting", 3000, "the profile connecting");
        }, () => hold(100), () => {
            const l = pieces(panel("vpn"), ListBox).find(x => x.visible);
            check("vpn state: no row moves", vpnRows(l).map(r => marks(r, l)), before.marks);
        },
        // ... and its focused field scrolls into the list's view
        () => scene("vpn/nm", {
                world: vpnWorld([nmSource(30, -1)])
            }), () => {
            const l = pieces(panel("vpn"), ListBox).find(x => x.visible);
            ok("vpn box: the list scrolls", l.scrolls, [l.contentHeight, l.height]);
            l.positionViewAtIndex(12, ListView.End);
            return hold(100);
        }, () => {
            Fixture.apply(vpnWorld([nmSource(30, 12)]));
            return waitFor(() => askField() !== null, 3000, "the password field focused");
        }, () => hold(300), () => {
            const l = pieces(panel("vpn"), ListBox).find(x => x.visible);
            const f = askField();
            ok("vpn box: the focused field in the list's view", f !== null && inView(l, f), f ? [f.mapToItem(l, 0, 0).y, f.height, l.height] : null);
        },
        // Thirty networks, the box on the last row: the row's place as tall as the box, every height exact (no
        // estimate of rows not made), the typed key kept while the box is scrolled out of view and back
        () => scene("network/default", {
                world: {
                    network: {
                        networks: nets(30)
                    }
                }
            }), () => hold(300), () => {
            panel("network").openPassword("Net 29");
            return waitFor(() => typing() !== null, 3000, "the last network's key field");
        }, () => hold(400), () => {
            const p = panel("network");
            const list = wifiList();
            const box = openBox(list);
            const head = box ? pieces(box, ItemRow)[0] : null;
            typing().text = "correct-horse";
            before = {
                field: typing(),
                box: box
            };
            before.height = box?.implicitHeight;
            ok("thirty: the box shows in the list", box !== null);
            ok("thirty: the box in the last row's place", box !== null && box.parent === list.itemAtIndex(29), box?.parent?.y);
            check("thirty: the row's place as tall as the box", box?.parent.height, box?.implicitHeight);
            check("thirty: the box its head, rowGap, its form, a row's inset", box?.height, box ? boxRule(box) : null);
            check("thirty: the list's content its rows and the box, from its top", [list.contentHeight, list.originY], [29 * (Theme.rowHeightTall + Theme.rowGap) + box.height, 0]);
            check("thirty: the list all of its room", list.height, list.room);
            check("thirty: the panel exactly the maximum, the body not scrolling", [p.implicitHeight, p.bodyScroll.scrolls], [Theme.panelMaxHeight, false]);
            ok("thirty: the box's head in the list's view", head !== null && inView(list, head), head?.mapToItem(list, 0, 0).y);
            list.positionViewAtBeginning();
            return hold(400);
        }, () => {
            const list = wifiList();
            const box = before.box;
            ok("thirty: scrolled up, the box out of the list's view", !inView(list, box), box.mapToItem(list, 0, 0).y);
            check("thirty: scrolled up, the content still exact", [list.contentHeight, list.originY], [29 * (Theme.rowHeightTall + Theme.rowGap) + box.height, 0]);
            check("thirty: scrolled up, the typed key kept", before.field.text, "correct-horse");
            list.positionViewAtEnd();
            return hold(400);
        }, () => {
            const list = wifiList();
            const box = before.box;
            check("thirty: back, the typed key kept", before.field.text, "correct-horse");
            ok("thirty: back, the box in the last row's place", box.parent === list.itemAtIndex(29), box.parent?.y);
            ok("thirty: back, the box's head in view", inView(list, pieces(box, ItemRow)[0]), pieces(box, ItemRow)[0].mapToItem(list, 0, 0).y);
            // Rows past the cache buffer unmade: the box leaves with its row's delegate and comes back to it
            list.allMade = false;
            list.positionViewAtBeginning();
            return hold(400);
        }, () => {
            const list = wifiList();
            const box = before.box;
            ok("unmade: the last row's delegate gone", list.itemAtIndex(29) === null, [list.contentY, list.cacheBuffer]);
            ok("unmade: the box in no delegate", box.parent === null, box.parent?.y);
            check("unmade: the typed key kept", before.field.text, "correct-horse");
            check("unmade: the box keeps its height out of any delegate", box.implicitHeight, before.height);
            check("unmade: its head keeps the list's lines", pieces(box, ItemRow)[0].lines, list.lines);
            // The list's height changing (a scan) asks for the focused line while the box is in no delegate:
            // the list stays where it is
            list.positionViewAtIndex(12, ListView.Beginning);
            before.at = list.contentY;
            find(panel("network"), "wifi").showOpen(false);
            return hold(400);
        }, () => {
            const list = wifiList();
            ok("unmade: asked while out, the list stays where it is", list.contentY === before.at && list.itemAtIndex(29) === null, [list.contentY, before.at]);
            list.positionViewAtEnd();
            return hold(400);
        }, () => {
            const list = wifiList();
            const box = before.box;
            ok("unmade: back, the box in the last row's place", box.parent !== null && box.parent === list.itemAtIndex(29), box.parent?.y);
            check("unmade: back, the typed key kept", before.field.text, "correct-horse");
            check("unmade: back, the place as tall as the box", box.parent.height, box.implicitHeight);
            // A box opened at a row with no delegate: the row made, the box's head in view
            const p = panel("network");
            p.forget();
            list.positionViewAtBeginning();
            return hold(400);
        }, () => {
            const list = wifiList();
            ok("unmade: far rows unmade again", list.itemAtIndex(28) === null, list.itemAtIndex(28)?.y);
            panel("network").openPassword("Net 28");
            return waitFor(() => typing() !== null, 3000, "Net 28's key field");
        }, () => hold(400), () => {
            const list = wifiList();
            const box = openBox(list);
            ok("unmade: opened far, the box in its row's place", box !== null && box.parent === list.itemAtIndex(28), box?.parent?.y);
            ok("unmade: opened far, its head in the list's view", box !== null && inView(list, pieces(box, ItemRow)[0]), box ? pieces(box, ItemRow)[0].mapToItem(list, 0, 0).y : null);
            list.allMade = true;
        },
        // The open network vanishing (Quickshell deletes it): the box stays in its row's place with what is typed
        // and the focus
        () => scene("network/default"), () => {
            Network.makeLive();
            return hold(300);
        }, () => {
            panel("network").openPassword("Cafe Lumen");
            return waitFor(() => typing() !== null, 3000, "Cafe Lumen's key field");
        }, () => hold(300), () => {
            const w = find(panel("network"), "wifi");
            const box = openBox(wifiList());
            typing().text = "hunter-two";
            before = {
                field: typing(),
                box: box,
                index: w.openIndex,
                marks: marks(pieces(box, ItemRow)[0], w)
            };
            Network.vanish("Cafe Lumen");
            return hold(400);
        }, () => {
            const w = find(panel("network"), "wifi");
            const list = wifiList();
            const box = before.box;
            ok("vanish open: the box stays open", w.rowBoxOpen && box.visible, [w.rowBoxOpen, box.visible]);
            ok("vanish open: in its row's place", w.openIndex === before.index && box.parent !== null && box.parent === list.itemAtIndex(before.index), [w.openIndex, before.index, box.parent?.y]);
            check("vanish open: its head where it was", marks(pieces(box, ItemRow)[0], w), before.marks);
            check("vanish open: the typed key kept", before.field.text, "hunter-two");
            ok("vanish open: the field keeps the focus", before.field.activeFocus, before.field.activeFocus);
        },
        // The header ends on the tabs: groupGap between their box and the header's line, under the Wired row too
        () => scene("network/wired"), () => {
            const h = panel("network").header;
            const tabs = pieces(h, Segmented).find(x => x.visible) ?? null;
            check("header: groupGap under the tabs, under the Wired row", tabs ? Math.round(h.height - tabs.mapToItem(h, 0, tabs.height).y) : null, Theme.groupGap);
        }, () => scene("network/default"), () => {
            const h = panel("network").header;
            const tabs = pieces(h, Segmented).find(x => x.visible) ?? null;
            check("header: groupGap under the tabs alone", tabs ? Math.round(h.height - tabs.mapToItem(h, 0, tabs.height).y) : null, Theme.groupGap);
        },
        // The answers by the request's kind
        () => scene("network/pair-passkey"), () => {
            const actions = pieces(panel("network"), FormActions).find(a => a.visible) ?? null;
            check("pair passkey: Cancel, Pair", actions ? pieces(actions, Button).filter(b => b.visible).map(b => b.text) : null, ["Cancel", "Pair"]);
        }, () => scene("network/pair-authorize"), () => {
            const actions = pieces(panel("network"), FormActions).find(a => a.visible) ?? null;
            check("pair authorize: Reject, Allow", actions ? pieces(actions, Button).filter(b => b.visible).map(b => b.text) : null, ["Reject", "Allow"]);
        }, () => scene("network/pair-display-passkey"), () => {
            const actions = pieces(panel("network"), FormActions).find(a => a.visible) ?? null;
            check("pair display: Cancel alone", actions ? pieces(actions, Button).filter(b => b.visible).map(b => b.text) : null, ["Cancel"]);
        },
        // A pairing request for a device found: an open Box in that device's row's place in the found list
        () => scene("network/pair-passkey"), () => hold(600), () => {
            const bt = find(panel("network"), "bluetooth");
            const nearby = pieces(bt, ListBox).filter(l => l.visible)[1] ?? null;
            const i = bt.nearbyDevices.findIndex(d => Bluez.isPairing(d));
            const box = nearby ? openBox(nearby) : null;
            ok("request: an open, temporary Box in the found list", box !== null && box.temporary, box?.temporary);
            ok("request: in its device's row's place", box !== null && i >= 0 && box.parent === nearby.itemAtIndex(i), [i, box?.parent?.y]);
            check("request: the place as tall as the box", box?.parent.height, box?.implicitHeight);
            check("request: the box its head, rowGap, its form, a row's inset", box?.height, box ? boxRule(box) : null);
            ok("request: its head the request row", box !== null && pieces(box, ItemRow)[0] instanceof PairRequest && pieces(box, ItemRow)[0].boxHead, box ? pieces(box, ItemRow)[0] : null);
            check("request: the rows above at their places", nearby?.itemAtIndex(i).y, i * (Theme.rowHeightTall + Theme.rowGap));
            check("request: the found list's content its rows and the box", nearby?.contentHeight, (bt.nearbyDevices.length - 1) * (Theme.rowHeightTall + Theme.rowGap) + box?.height);
            check("request: no Divider in the found list", pieces(nearby, Divider).filter(d => d.visible).length, 0);
            ok("request: the found list fades into the box's fill", Qt.colorEqual(pieces(nearby, ScrollFade)[0]?.ground, Theme.selection), pieces(nearby, ScrollFade)[0]?.ground);
            check("request: the typed code its field's", bt.codeField()?.text, "4821");
            const body = panel("network").bodyScroll;
            ok("request: the body scrolls, the whole box in its view", body.scrolls && box !== null && inView(body.flick, box), [body.scrolls, box ? box.mapToItem(body.flick, 0, 0).y : null, box?.height, body.height]);
        },
        // Many devices found, the request for the last: every found row made, the content exact
        () => scene("network/pair-passkey", {
                world: {
                    bluetooth: {
                        searching: true,
                        visible: true,
                        devices: [
                            {
                                name: "WH-1000XM4",
                                icon: "audio-headset",
                                paired: true
                            }
                        ].concat(Array.from({
                            length: 30
                        }, (_, i) => ({
                                    name: "Found " + String(i).padStart(2, "0"),
                                    icon: "phone"
                                }))),
                        request: {
                            kind: "passkey",
                            name: "Found 29"
                        }
                    }
                }
            }), () => hold(600), () => {
            const bt = find(panel("network"), "bluetooth");
            const nearby = pieces(bt, ListBox).filter(l => l.visible)[1] ?? null;
            const box = nearby ? openBox(nearby) : null;
            const i = bt.nearbyDevices.findIndex(d => Bluez.isPairing(d));
            ok("many found: the request in its device's row's place", box !== null && i === 29 && box.parent === nearby.itemAtIndex(i), [i, box?.parent?.y]);
            check("many found: the content its rows and the box, from its top", nearby ? [nearby.contentHeight, nearby.originY] : null, [29 * (Theme.rowHeightTall + Theme.rowGap) + box?.height, 0]);
            ok("many found: the request's head in the list's view", box !== null && inView(nearby, pieces(box, ItemRow)[0]), box ? [pieces(box, ItemRow)[0].mapToItem(nearby, 0, 0).y, nearby.contentY, nearby.originY, nearby.contentHeight, nearby.height, nearby.cacheBuffer, nearby.revealedItem === box, panel("network").bodyScroll.contentY] : null);
        },
        // Opened while a profile already asks: its field keeps the focus (the view takes it only without a form)
        () => scene("vpn/nm", {
                world: vpnWorld([nmSource(3, 2)])
            }), () => hold(300), () => {
            ok("vpn box: opened while asking, the field has the focus", askField() !== null);
        }]
}

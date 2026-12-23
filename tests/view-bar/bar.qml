import qs.controls
import qs.patterns
import qs.widgets

    // tests/view-bar: the bar, the dock, the peeks and the tray (cut into
    // the gallery shell by test.sh; `root`, `body`, `screen` and `pointer`
    // are the gallery's). Tray is the gallery's fake: its `calls` list what
    // the items and their menu entries were asked.
    GalleryRunner {
        id: t

        prefix: "bar: "
        gallery: root
        body: body

        function bar(): var {
            return body.item.header;
        }

        function zones(): var {
            return findAll(bar(), it => it.foldRoom !== undefined && it.slotList !== undefined);
        }

        // An item's left and right edge in the bar
        function span(it: var): var {
            const p = it.mapToItem(bar(), 0, 0);
            return [p.x, p.x + it.width];
        }

        // The drawn left and right ends of a zone's shown parts, in the bar
        // (the clock's: its text, which elides inside the part)
        function drawn(zone: var): var {
            const clock = clockLabel();
            const parts = zone.slotList.filter(s => s.shown).map(s => find(s, it => it === clock) !== null ? span(clock) : span(s));
            return [Math.min(...parts.map(p => p[0])), Math.max(...parts.map(p => p[1]))];
        }

        function clockLabel(): var {
            return find(bar(), it => it instanceof Text && it.text === Clock.bar && it.visible);
        }

        // The left, centre and right zones by where they sit
        function sides(): var {
            const z = zones().slice().sort((a, b) => span(a)[0] - span(b)[0]);
            const centre = z.find(x => x.names.includes("clock"));
            return {
                left: z.filter(x => x !== centre)[0],
                centre: centre,
                right: z.filter(x => x !== centre)[1]
            };
        }

        // The gap kept on both sides of the drawn centre zone
        function gapsOk(what: string): void {
            const s = sides();
            const c = drawn(s.centre);
            const l = drawn(s.left), r = drawn(s.right);
            ok(`${what}: barGroupGap before the centre`, c[0] - l[1] >= Theme.barGroupGap - 0.5, [c[0] - l[1], Theme.barGroupGap]);
            ok(`${what}: barGroupGap after the centre`, r[0] - c[1] >= Theme.barGroupGap - 0.5, [r[0] - c[1], Theme.barGroupGap]);
            ok(`${what}: the bar within its limit`, bar().width <= Theme.barMaxWidth + 0.5, [bar().width, Theme.barMaxWidth]);
        }

        function dockItem(mode: string): var {
            return find(body.item, it => it.mode === mode && it.discShown !== undefined);
        }

        function trayView(): var {
            return body.item.panels.tray;
        }

        function trayCalls(fn: string): var {
            return Tray.calls.filter(c => c.fn === fn).map(c => c.args);
        }

        // A notification peek's view and its buttons, left to right
        function peek(): var {
            return body.item.header;
        }

        function buttons(): var {
            return pieces(peek(), Button).filter(b => b.visible).sort((a, b) => a.mapToItem(null, 0, 0).x - b.mapToItem(null, 0, 0).x);
        }

        // The udiskie menu of every kind of entry (TrayMenu maps them)
        readonly property var kinds: [
            {
                text: "Mount all"
            },
            {
                separator: true
            },
            {
                text: "Eject",
                enabled: false
            },
            {
                text: "Notify",
                check: "checkbox",
                checked: true
            },
            {
                text: "Quiet",
                check: "radio"
            },
            {
                text: "Plain checked",
                checked: true
            },
            {
                text: "Devices",
                children: [
                    {
                        text: "Backup (sdb1)"
                    },
                    {
                        text: "Photos (sdc1)"
                    }
                ]
            }
        ]

        steps: [
            // The zones keep their gap at the bar's limit: the tray folds
            // first (bar/everything-max: the clock fits once it has)
            () => scene("bar/everything-max"),
            () => {
                gapsOk("everything-max");
                ok("everything-max: the clock whole", clockLabel()?.truncated === false, clockLabel()?.truncated);
            },
            // A little narrower: the tray gives up an icon, the clock stays
            // whole (the tray's room counts the centre's whole width)
            () => scene("bar/everything-max", {
                    world: Object.assign({}, root.scenarios.find(x => x.name === "bar/everything-max").world, {
                        screen: {
                            width: 1300,
                            height: 768
                        }
                    })
                }),
            () => {
                gapsOk("1300");
                ok("1300: the tray folds before the clock elides", clockLabel()?.truncated === false, [clockLabel()?.width, clockLabel()?.implicitWidth, IslandState.barFoldCount]);
                // The side zones' room leaves the centre its whole width and
                // both gaps
                const centre = sides().centre;
                const need = 2 * (bar().sideBudget + Theme.barPadding) + centre.implicitWidth + 2 * Theme.barGroupGap;
                ok("1300: the tray's room leaves the centre whole", need <= Theme.barMaxWidth + 0.5, [need, Theme.barMaxWidth]);
            },
            // The tray in the centre zone folds to what the sides leave it
            () => scene("bar/everything-max", {
                    settings: Fixture.merge(root.scenarios.find(x => x.name === "bar/everything-max").settings ?? {}, {
                        bar: {
                            center: ["clock", "tray"],
                            right: ["layout", "battery"]
                        }
                    })
                }),
            () => {
                gapsOk("tray in the centre");
                ok("tray in the centre: it folds before the clock elides", clockLabel()?.truncated === false, [clockLabel()?.width, clockLabel()?.implicitWidth, IslandState.barFoldCount]);
                ok("tray in the centre: it folds", IslandState.barFoldCount < Tray.items.length, [IslandState.barFoldCount]);
            },
            // Narrower with the tray in the centre and a clock twice as
            // long: the tray folds all the way, then the clock elides and
            // takes only its elided width, the tray beside it within the gap
            () => scene("bar/everything-max", {
                    settings: Fixture.merge(root.scenarios.find(x => x.name === "bar/everything-max").settings ?? {}, {
                        bar: {
                            center: ["clock", "tray"],
                            right: ["layout", "battery"]
                        },
                        clock: {
                            bar: "{date} · {time} · {date}"
                        }
                    }),
                    world: Object.assign({}, root.scenarios.find(x => x.name === "bar/everything-max").world, {
                        screen: {
                            width: 853,
                            height: 480
                        }
                    })
                }),
            () => {
                gapsOk("tray in the centre, narrow");
                ok("tray in the centre, narrow: the clock elides", clockLabel()?.truncated === true, [clockLabel()?.width, clockLabel()?.implicitWidth]);
                check("tray in the centre, narrow: the tray folded first", IslandState.barFoldCount, 0);
                // The centre as drawn, centred in its room
                const centre = sides().centre;
                const c = drawn(centre);
                const mid = bar().width / 2;
                ok("tray in the centre, narrow: the centre within its room", c[0] >= mid - centre.room / 2 - 0.5 && c[1] <= mid + centre.room / 2 + 0.5, [c, mid, centre.room]);
            },
            // Narrower: the tray folded as far as it goes, the clock elides
            // and the gap stays
            () => scene("bar/everything-max", {
                    world: Object.assign({}, root.scenarios.find(x => x.name === "bar/everything-max").world, {
                        screen: {
                            width: 853,
                            height: 480
                        }
                    })
                }),
            () => {
                gapsOk("narrow");
                ok("narrow: the clock elides", clockLabel()?.truncated === true, clockLabel()?.truncated);
                check("narrow: the tray folded first", IslandState.barFoldCount, 0);
            },
            // A caption's value is whole; its name gives way
            () => scene("bar/caption-workspace-named"),
            () => {
                const cap = find(bar(), it => it.iconRoom !== undefined && it.room !== undefined);
                const labels = findAll(cap, it => it instanceof Text && it.visible);
                const value = labels.find(l => l.text.startsWith(" · "));
                const name = labels.find(l => l !== value);
                ok("caption: a value", value !== undefined, labels.map(l => l.text));
                check("caption: the value's width is its own", value?.width, Math.ceil(value?.implicitWidth ?? -1));
                check("caption: the value, the windows", value?.text, " · 3 windows");
                ok("caption: the name gives way", name?.truncated === true, [name?.text, name?.width, name?.implicitWidth]);
                check("caption: the name holds the workspace's own name", name?.text, "Workspace 2 · research-and-reading-notes");
            },
            // The dock's pressed shade, while held
            () => scene("bar/dock-hover"),
            () => {
                const it = dockItem("sound");
                const shade = () => find(it, c => c instanceof Rectangle && String(c.color) === String(Theme.pressShade));
                ok("pressed: a shade", shade() !== null);
                check("pressed: not while only hovered", shade()?.visible, false);
                pointer.mousePress(it, it.width / 2, it.height / 2);
                check("pressed: shown while held", [it.pressed, shade()?.visible], [true, true]);
                check("pressed: over the disc, as large", [shade()?.width, shade()?.radius], [it.width, it.width / 2]);
                pointer.mouseRelease(it, -40, -40);
                check("pressed: gone once let go", shade()?.visible, false);
            },
            // Do not disturb: the moon in the bell's place, the count kept
            () => scene("bar/dock-dnd"),
            () => {
                const it = dockItem("notifications");
                check("dnd: the moon", it?.icon, "moon");
                ok("dnd: the count kept", it?.count > 0 && it?.count === Notifications.unread, [it?.count, Notifications.unread]);
            },
            () => scene("bar/dock-badge-many"),
            () => {
                const it = dockItem("notifications");
                ok("dnd off: the bell", it?.icon !== "moon", it?.icon);
            },
            // A notification's long actions: a line of their own at the
            // text column, the primary first; the peek grows by that line
            () => scene("peek/notification-hover-long-actions"),
            () => {
                const p = peek();
                const b = buttons();
                check("long actions: below the lines", p.slotBelow, true);
                check("long actions: the buttons", b.map(x => [x.text, x.kind]), [["Mark as read", "primary"], ["Remind me in an hour", "secondary"]]);
                const title = find(p, it => it instanceof Text && it.text.startsWith("Thunderbird"));
                const tx = title.mapToItem(null, 0, 0);
                const bx = b[0].mapToItem(null, 0, 0);
                ok("long actions: at the text column", Math.abs(bx.x - tx.x) <= 0.5, [bx.x, tx.x]);
                ok("long actions: under the lines", bx.y >= tx.y + title.height, [bx.y, tx.y + title.height]);
                ok("long actions: the title whole again", title.truncated === false, title.text);
                check("long actions: the peek one line taller", p.implicitHeight, Theme.notificationPeekHeight + b[0].height + Theme.gap);
            },
            // Short ones beside the lines, the primary last, at the edge
            () => scene("peek/notification-hover"),
            () => {
                const p = peek();
                const b = buttons();
                check("short actions: beside the lines", p.slotBelow, false);
                check("short actions: the primary last", b.map(x => [x.text, x.kind]), [["Reply", "secondary"], ["Open", "primary"]]);
                check("short actions: the peek keeps its height", p.implicitHeight, Theme.notificationPeekHeight);
            },
            // The default action is the primary wherever the app lists it
            () => scene("peek/notification-hover", {
                    world: {
                        notifications: {
                            history: [
                                {
                                    app: "Signal",
                                    desktop: "signal-desktop",
                                    summary: "Alex",
                                    body: "Are we still on for lunch at 12?",
                                    age: 2,
                                    actions: [
                                        {
                                            id: "reply",
                                            text: "Reply"
                                        },
                                        {
                                            id: "default",
                                            text: "Open"
                                        }
                                    ]
                                }
                            ]
                        }
                    }
                }),
            () => {
                check("default listed last: still the primary, last", buttons().map(x => [x.text, x.kind]), [["Reply", "secondary"], ["Open", "primary"]]);
            },
            // The wheel on a peek: a notch up ends it (a touchpad's small steps add up), a notch down
            // does nothing; with natural scrolling the fingers moving up end it too
            () => scene("peek/notification"),
            () => {
                const p = peek();
                p.wheel({
                    angleDelta: Qt.point(0, -120),
                    inverted: false
                });
                check("wheel: a notch down leaves the peek", IslandState.mode, "peek");
                p.wheel({
                    angleDelta: Qt.point(0, 60),
                    inverted: false
                });
                check("wheel: half a notch up leaves it", IslandState.mode, "peek");
                p.wheel({
                    angleDelta: Qt.point(0, 60),
                    inverted: false
                });
                ok("wheel: a whole notch up ends it", IslandState.mode !== "peek", IslandState.mode);
            },
            () => scene("peek/notification"),
            () => {
                peek().wheel({
                    angleDelta: Qt.point(0, -120),
                    inverted: true
                });
                ok("wheel: natural scrolling: up ends it", IslandState.mode !== "peek", IslandState.mode);
            },
            // Status peeks: the label drops first
            () => scene("peek/layout-long"),
            () => {
                const lr = piece(peek(), LevelRow);
                check("layout-long: the label drops", [lr.labelDrops, lr.textFit], [true, "label"]);
                const shownText = findAll(lr, it => it instanceof Text && it.visible).map(x => x.text);
                ok("layout-long: \"Keyboard layout\" gone, the name stays", !shownText.includes("Keyboard layout") && shownText.includes("English (US, intl., with dead keys)"), shownText);
            },
            () => scene("peek/output-long"),
            () => {
                const lr = piece(peek(), LevelRow);
                check("output-long: the label drops", [lr.labelDrops, lr.valueFit], [true, "label"]);
                const shownText = findAll(lr, it => it instanceof Text && it.visible).map(x => x.text);
                ok("output-long: \"now playing here\" gone", !shownText.includes("now playing here"), shownText);
            },
            // A level peek's row shows the level, it takes no typing
            () => scene("peek/volume"),
            () => {
                const lr = piece(peek(), LevelRow);
                check("volume: a level row without typing", [lr !== null, lr?.typing], [true, false]);
            },
            () => scene("peek/output"),
            () => {
                const lr = piece(peek(), LevelRow);
                check("output: both fit, nothing drops", lr.labelDrops, false);
            },
            // Over a fullscreen window a normal notification waits, a
            // critical one peeks (peek.fullscreen "quiet")
            () => scene("peek/over-fullscreen-critical", {
                    steps: [],
                    world: Object.assign({}, root.scenarios.find(x => x.name === "peek/over-fullscreen-critical").world, {
                        notifications: {
                            history: root.scenarios.find(x => x.name === "peek/over-fullscreen-critical").world.notifications.history,
                            waiting: [0]
                        }
                    })
                }),
            () => {
                const src = sourceMaker.createObject(t);
                check("fullscreen: the window is there", IslandState.fullscreenWindow, true);
                check("fullscreen: a critical one peeks", src.best()?.summary, "Battery low");
                src.destroy();
            },
            () => scene("peek/over-fullscreen-critical", {
                    steps: [],
                    world: {
                        compositor: {
                            fullscreen: true
                        },
                        notifications: {
                            history: [
                                {
                                    app: "Signal",
                                    summary: "Alex",
                                    body: "Lunch?",
                                    age: 0
                                }
                            ],
                            waiting: [0]
                        }
                    }
                }),
            () => {
                const src = sourceMaker.createObject(t);
                check("held: a normal one waits over the fullscreen window", src.best(), null);
                src.destroy();
            },
            () => scene("peek/over-fullscreen-critical", {
                    steps: [],
                    world: {
                        notifications: {
                            history: [
                                {
                                    app: "Signal",
                                    summary: "Alex",
                                    body: "Lunch?",
                                    age: 0
                                }
                            ],
                            waiting: [0]
                        }
                    }
                }),
            () => {
                const src = sourceMaker.createObject(t);
                check("held: without the window it peeks", src.best()?.summary, "Alex");
                src.destroy();
                // Hidden by the user: at rest only, every output's side strip too
                IslandState.userHidden = true;
                check("user hidden: the notch hides at rest", IslandState.hidden, true);
                IslandState.open("sound", false);
                return hold(200);
            },
            () => {
                check("user hidden: an opened view still shows", [IslandState.mode, IslandState.hidden], ["sound", false]);
                IslandState.close();
                return hold(200);
            },
            () => {
                check("user hidden: hidden again at rest", IslandState.hidden, true);
                IslandState.userHidden = false;
                check("user hidden: shown again", IslandState.hidden, false);
            },
            // The tray's menu: the app's entries as the island's Menu rows
            () => scene("tray/menu", {
                    world: {
                        tray: [
                            {
                                id: "udiskie",
                                title: "udiskie",
                                icon: "@/images/tray-08.png",
                                menu: t.kinds
                            }
                        ]
                    },
                    settings: {
                        bar: {
                            right: ["battery"]
                        }
                    }
                }),
            () => waitFor(() => menu().shown && menu().height > 0, 3000, "the tray menu"),
            () => {
                const m = menu();
                const row = find(trayView(), it => it.title === "udiskie" && it.modelData !== undefined);
                check("menu: anchored at the row", IslandState.menuSpec?.anchorItem === row, true);
                const mr = m.mapToItem(null, 0, 0), rr = row.mapToItem(null, 0, 0);
                ok("menu: its end on the row's end", Math.abs(mr.x + m.width - (rr.x + row.width)) <= 1, [mr.x + m.width, rr.x + row.width]);
                ok("menu: under the row", mr.y >= rr.y + row.height, [mr.y, rr.y + row.height]);
                check("menu: the entries' texts, plain", m.items.map(e => e.text), ["Mount all", "", "Eject", "Notify", "Quiet", "Plain checked", "Devices"]);
                check("menu: separators", m.items.map(e => e.isSeparator), [false, true, false, false, false, false, false]);
                check("menu: disabled", m.items.map(e => e.enabled), [true, true, false, true, true, true, true]);
                check("menu: checks only on checkable entries", m.items.map(e => e.checkState), [Qt.Unchecked, Qt.Unchecked, Qt.Unchecked, Qt.Checked, Qt.Unchecked, Qt.Unchecked, Qt.Unchecked]);
                check("menu: submenus", m.items.map(e => e.hasChildren), [false, false, false, false, false, false, true]);
                const rows = pieces(m, MenuRow);
                check("menu: a MenuRow each", rows.length, m.items.length);
                check("menu: rows as separators", rows.map(r => r.separator), [false, true, false, false, false, false, false]);
                check("menu: rows usable", rows.map(r => r.usable), [true, false, false, true, true, true, true]);
                // The check and the chevron icons drawn in the rows
                const drawnIcon = (r, name) => findAll(r, it => it instanceof Icon && it.name === name && it.visible).length > 0;
                check("menu: a check drawn on Notify only", rows.map(r => drawnIcon(r, "check")), [false, false, false, true, false, false, false]);
                check("menu: › on Devices", rows.map(r => drawnIcon(r, "chevron-right")), [false, false, false, false, false, false, true]);
                check("menu: nothing asked yet", trayCalls("triggered"), []);
                ok("menu: the island's menu has the keyboard", m.activeFocus, m.activeFocus);
                // The submenu beside
                m.pick(6);
                return waitFor(() => m.submenu !== null && m.submenu.shown, 3000, "the submenu");
            },
            () => {
                const sub = menu().submenu;
                check("submenu: its entries", sub.items.map(e => e.text), ["Backup (sdb1)", "Photos (sdc1)"]);
                check("submenu: a pick from it waits", trayCalls("triggered"), []);
                Tray.calls = [];
                sub.pick(1);
                return waitFor(() => !IslandState.menuShown, 3000, "the menu closed by the pick");
            },
            () => {
                check("submenu: triggered once", trayCalls("triggered"), [["udiskie", "Photos (sdc1)"]]);
                check("pick: the island closed first", IslandState.mode, "rest");
                IslandState.open("tray", false);
                return waitFor(() => trayView()?.visible === true, 3000, "the tray list again");
            },
            () => {
                Tray.calls = [];
                trayView().openMenu("udiskie");
                return waitFor(() => menu().shown, 3000, "the menu again");
            },
            () => {
                menu().pick(0);
                return waitFor(() => !IslandState.menuShown, 3000, "closed by the pick");
            },
            () => {
                check("pick: triggered once", trayCalls("triggered"), [["udiskie", "Mount all"]]);
                IslandState.open("tray", false);
                return waitFor(() => trayView()?.visible === true, 3000, "the tray list again");
            },
            // A disabled entry and a separator take no pick
            () => {
                Tray.calls = [];
                trayView().openMenu("udiskie");
                return waitFor(() => menu().shown, 3000, "the menu again");
            },
            () => {
                const m = menu();
                check("disabled: no pick", [m.pick(2), m.pick(1)], [false, false]);
                check("disabled: nothing triggered", trayCalls("triggered"), []);
                m.press(Qt.Key_Escape);
                return waitFor(() => !IslandState.menuShown, 3000, "closed by Esc");
            },
            () => {
                check("esc: nothing triggered", trayCalls("triggered"), []);
                check("esc: the list stays", IslandState.mode, "tray");
                // A menu whose entries come late: another menu opens
                // meanwhile, the entries then don't take its place
                Tray.menusPending = true;
                trayView().openMenu("udiskie");
                return hold(200);
            },
            () => {
                check("late: nothing shown before the entries", IslandState.menuShown, false);
                IslandState.openMenu({
                    anchorItem: trayView(),
                    entries: [
                        {
                            text: "Other"
                        }
                    ],
                    source: t
                });
                return waitFor(() => menu().shown, 3000, "the other menu");
            },
            () => {
                Tray.feedMenus();
                return hold(300);
            },
            () => {
                check("late: the other menu stays", [IslandState.menuSpec?.source === t, menu().items.map(e => e.text)], [true, ["Other"]]);
                menu().press(Qt.Key_Escape);
                return waitFor(() => !IslandState.menuShown, 3000, "the other menu closed by Esc");
            },
            () => hold(300),
            () => {
                check("late: the late entries show nothing after", IslandState.menuShown, false);
                check("late: nothing triggered", trayCalls("triggered"), []);
            },
            // The bar opened by the pointer (not pinned): a tray icon's menu
            // takes the keyboard while it shows (Focus brings it over
            // from the output that had it), and gives it back on close
            () => scene("bar/default", {
                    world: {
                        tray: [
                            {
                                id: "udiskie",
                                title: "udiskie",
                                icon: "@/images/tray-08.png",
                                menu: t.kinds
                            }
                        ],
                        compositor: {
                            focusedOutput: "OTHER-1"
                        }
                    },
                    steps: [["open", "bar"]]
                }),
            () => {
                IslandState.open("bar", true);
                check("bar: hover-opened", [IslandState.mode, IslandState.pinned], ["bar", false]);
                check("bar: nothing to give back yet", Focus.focusReturn, "");
                const icon = find(bar(), it => it.item?.id === "udiskie" && it.tint !== undefined);
                ok("bar: the icon", icon !== null);
                pointer.mouseClick(icon, icon.width / 2, icon.height / 2, Qt.RightButton);
                return waitFor(() => menu().shown, 3000, "the icon's menu");
            },
            () => {
                const icon = find(bar(), it => it.item?.id === "udiskie" && it.tint !== undefined);
                const m = menu();
                check("bar menu: at the icon, its start on the icon's", Math.round(m.mapToItem(null, 0, 0).x), Math.round(icon.mapToItem(null, 0, 0).x));
                ok("bar menu: the keyboard", m.activeFocus, m.activeFocus);
                check("bar menu: still not pinned", IslandState.pinned, false);
                check("bar menu: the keyboard taken from the other output", Focus.focusReturn, "OTHER-1");
                check("bar menu: holds the island", IslandState.menuShown, true);
                m.press(Qt.Key_Escape);
                return waitFor(() => !IslandState.menuShown, 3000, "closed by Esc");
            },
            () => {
                check("bar menu: closed, the island let go", IslandState.menuShown, false);
                check("bar menu: the keyboard given back", Focus.focusReturn, "");
            },
            // An item's name and detail, the real Tray's rules (TrayItems.js)
            () => {
                check("names: the title names it", Tray.nameOf({
                    title: "Steam",
                    tooltipTitle: "Other",
                    id: "steam"
                }), "Steam");
                check("names: else the tooltip title's first line", Tray.nameOf({
                    title: "",
                    tooltipTitle: "<b>Nextcloud</b><br>Synced",
                    id: "nc"
                }), "Nextcloud");
                check("names: else the id", Tray.nameOf({
                    title: "",
                    tooltipTitle: "",
                    id: "nc"
                }), "nc");
                check("names: the detail is the description's first line", Tray.detailOf({
                    title: "A",
                    tooltipTitle: "A",
                    tooltipDescription: "<i>Up to date</i>"
                }), "Up to date");
                check("names: else a tooltip title other than the name", Tray.detailOf({
                    title: "A",
                    tooltipTitle: "B",
                    tooltipDescription: ""
                }), "B");
                check("names: none when that is the name", Tray.detailOf({
                    title: "A",
                    tooltipTitle: "A",
                    tooltipDescription: ""
                }), "");
            },
            // tray.hide leaves items out by id or title, any case
            () => scene("tray/default", {
                    settings: {
                        tray: {
                            hide: ["STEAM", "network"]
                        }
                    }
                }),
            () => {
                const ids = Tray.shown.map(i => i.id);
                check("hide: by id and by title, any case", ["steam", "nm-applet", "nextcloud"].map(id => ids.includes(id)), [false, false, true]);
            }
        ]
    }

    Component {
        id: sourceMaker

        NotificationSource {}
    }

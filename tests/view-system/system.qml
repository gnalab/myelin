import qs.controls
import qs.patterns
import qs.widgets

    // tests/view-system: the notifications and settings panels (cut into
    // the gallery shell by test.sh; `root`, `body`, `screen` and `pointer`
    // are the gallery's). Notifications is the gallery's fixture; Settings
    // the real one, a scenario's settings and overrides loaded into it.
    GalleryRunner {
        id: t

        // Measures taken in one step, read in the next
        property var before: ({})

        prefix: "system: "
        gallery: root
        body: body

        // The settings page's selected row (its ListBox delegate)
        function selectedRow(p: var): var {
            return p.listBox.itemAtIndex(p.selected - p.topCount);
        }

        // The settings page's row of `key` or group `id` in the list shown
        function rowOf(p: var, match: var): var {
            for (let i = 0; i < p.listBox.count; i++) {
                const row = p.listBox.itemAtIndex(i);
                if (row && match(row.modelData))
                    return row;
            }
            return null;
        }

        // `item`'s right edge in `p`
        function right(item: var, p: var): real {
            return item.mapToItem(p, item.width, 0).x;
        }

        // A fold header's state: [its hover fill shown, its chevron's name]
        function foldState(header: var): var {
            const fill = pieces(header, HoverFill)[0] ?? null;
            const chevron = pieces(header, Icon).find(i => i.visible && i.name.startsWith("chevron-")) ?? null;
            return [fill?.shown ?? null, chevron?.name ?? null];
        }

        // A notification group's box of `app`
        function groupBox(p: var, app: string): var {
            return pieces(p, GroupBox).find(b => b.visible && b.group.appName === app) ?? null;
        }

        steps: [
            // DND: the steps that don't fit fold into +n (thirteen of them
            // and a morning), the minus kept, ∞ beside them inside the panel
            () => scene("notifications/dnd-steps-many", {
                    settings: {
                        notifications: {
                            dnd: {
                                steps: [5, 10, 15, 30, 45, 60, 90, 120, 180, 240, 480, 720, 1440],
                                morning: "08:00"
                            }
                        }
                    }
                }),
            () => {
                const p = panel("notifications");
                const dnd = find(p, "dnd");
                ok("dnd: the header is there", dnd !== null);
                const row = dnd.steps;
                ok("dnd: some steps folded", row.folded.length > 0, row.folded.length);
                const more = pieces(row, Chip).find(c => c.visible && c.text === "+" + row.folded.length) ?? null;
                ok("dnd: the +n chip counts them", more !== null, texts(row.folded));
                ok("dnd: the minus never folds", !row.folded.some(e => e.kind === "less"));
                ok("dnd: no ∞ among the steps", !dnd.entries.some(e => e.text === "∞"));
                const forever = dnd.forever;
                ok("dnd: ∞ shown", forever.visible && forever.text === "∞");
                ok("dnd: ∞ inside the panel", right(forever, p) <= p.width - p.padding + 0.5, `${right(forever, p)} > ${p.width - p.padding}`);
                ok("dnd: ∞ after the steps", forever.mapToItem(p, 0, 0).x >= right(row, p) - 0.5);
                // +n opens the island's menu (over the panel, not inside it)
                more.clicked();
                ok("dnd: +n opens the island's menu", IslandState.menuSpec?.anchorItem === more);
                ok("dnd: its own menu stays shut", !row.menu.shown);
                IslandState.closeMenu();
            },
            // Clear all in the footer with the count
            () => scene("notifications/default"),
            () => {
                const p = panel("notifications");
                const f = p.footer;
                ok("footer: a PanelFooter", f instanceof PanelFooter, String(f));
                ok("footer: shown", f.visible);
                const n = Notifications.history.length;
                check("footer: the count", f.count, n + (n === 1 ? " notification" : " notifications"));
                const clear = pieces(f, Button).find(b => b.text === "Clear all") ?? null;
                ok("footer: Clear all in it", clear !== null && clear.visible);
                ok("footer: no Clear all in the body", !pieces(p.bodyScroll, Button).some(b => b.text === "Clear all"));
                // Every entry's actions fold into the island's menu
                const acts = pieces(p, FoldRow, "actions");
                ok("actions: each entry's +n opens the island's menu", acts.length > 0 && acts.every(r => r.menuHost === IslandState), acts.length);
            },
            // A selected entry's actions: the default one first and
            // primary, else the app's first one primary (as on the peek)
            () => scene("notifications/default", {
                    world: {
                        notifications: {
                            history: [
                                {
                                    app: "Signal",
                                    desktop: "signal-desktop",
                                    summary: "Alex",
                                    body: "Lunch?",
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
                                },
                                {
                                    app: "Thunderbird",
                                    desktop: "thunderbird",
                                    summary: "Invoice",
                                    body: "Ready.",
                                    age: 5,
                                    actions: [
                                        {
                                            id: "read",
                                            text: "Mark as read"
                                        },
                                        {
                                            id: "later",
                                            text: "Later"
                                        }
                                    ]
                                }
                            ]
                        }
                    }
                }),
            () => {
                const p = panel("notifications");
                const shownButtons = () => pieces(p, FoldRow, "actions").filter(r => r.visible).reduce((all, r) => all.concat(pieces(r, Button).filter(b => b.visible)), []).sort((a, b) => a.mapToItem(null, 0, 0).x - b.mapToItem(null, 0, 0).x).map(b => [b.text, b.kind]);
                check("actions: the default first and primary", shownButtons(), [["Open", "primary"], ["Reply", "secondary"]]);
                p.selectAt(1);
                return hold(300);
            },
            () => {
                const p = panel("notifications");
                const shownButtons = pieces(p, FoldRow, "actions").filter(r => r.visible).reduce((all, r) => all.concat(pieces(r, Button).filter(b => b.visible)), []).sort((a, b) => a.mapToItem(null, 0, 0).x - b.mapToItem(null, 0, 0).x).map(b => [b.text, b.kind]);
                check("actions: without a default the first primary", shownButtons, [["Mark as read", "primary"], ["Later", "secondary"]]);
            },
            () => scene("notifications/empty"),
            () => {
                const p = panel("notifications");
                ok("footer: none while empty", !p.footer.visible);
                check("footer: no room taken", p.footerRoom, 0);
            },
            // An unknown muted app's key in the code role
            () => scene("notifications/muted-open-many"),
            () => {
                const p = panel("notifications");
                const labels = pieces(p, Label);
                const key = labels.find(l => l.text === "com.example.UnknownTool") ?? null;
                ok("muted: the unknown key shows", key !== null && key.visible);
                check("muted: in the mono font", key?.font.family, Theme.monoFont);
                const known = labels.find(l => l.text === "Thunderbird" && l.visible && l.font.family === Theme.font) ?? null;
                ok("muted: a named app in the body font", known !== null);
            },
            // settings.overrides false: Mute and Unmute greyed out
            () => scene("notifications/muted-declared"),
            () => {
                const p = panel("notifications");
                const mute = pieces(p, IconButton).find(b => b.name.startsWith("Mute Signal")) ?? null;
                ok("declared: Mute is there", mute !== null);
                check("declared: Mute greyed out", mute?.enabled, false);
                ok("declared: Mute says why", mute !== null && mute.name.endsWith("Declared in settings.json"), mute?.name);
                const unmute = pieces(p, Button).filter(b => b.text === "Unmute" && b.visible);
                check("declared: three Unmute", unmute.length, 3);
                ok("declared: Unmute greyed out", unmute.every(b => !b.enabled));
                const section = piece(p, Section);
                check("declared: the section's status", section?.status, "Declared in settings.json");
            },
            // The selection in view: its card's padding under it; a move (moveBy) with
            // Theme.scrollAhead tall rows past it; the first entry: the list at its top
            () => scene("notifications/many"),
            () => {
                const p = panel("notifications");
                const f = p.bodyScroll.flick;
                ok("reveal: grouped, a card's padding under each entry", p.grouped && p.boxInset > 0, p.boxInset);
                ok("reveal: the list scrolls", f.contentHeight > f.height, [f.contentHeight, f.height]);
                p.selectAt(5);
                return hold(300);
            },
            () => {
                const p = panel("notifications");
                const f = p.bodyScroll.flick;
                const r = p.selectedRow;
                const bottom = r.mapToItem(f.contentItem, 0, 0).y + r.height;
                ok("reveal: the list moved to the entry", f.contentY > 0, f.contentY);
                check("reveal: the entry and its card's padding at the lower edge", Math.round(f.contentY + f.height - bottom), p.boxInset);
                p.moveBy(1);
                return hold(300);
            },
            () => {
                const p = panel("notifications");
                const f = p.bodyScroll.flick;
                const r = p.selectedRow;
                const bottom = r.mapToItem(f.contentItem, 0, 0).y + r.height;
                const max = f.contentHeight - f.height;
                ok("reveal: a move: the list not at its end", f.contentY < max - 0.5, [f.contentY, max]);
                check("reveal: a move: the padding and scrollAhead tall rows under it", Math.round(f.contentY + f.height - bottom), Math.round(p.boxInset + Theme.scrollAhead * Theme.rowHeightTall));
                p.selectAt(0);
                return hold(300);
            },
            () => {
                const f = panel("notifications").bodyScroll.flick;
                check("reveal: the first entry: the list at its top", f.contentY, 0);
            },
            // A folding Section (the muted apps): the pointer lights its header, a click opens it
            () => scene("notifications/muted"),
            () => {
                const s = pieces(panel("notifications"), Section).find(x => x.visible && x.folds) ?? null;
                ok("fold: the muted section folds", s !== null);
                check("fold: closed, its chevron right", [s.folded, foldState(s.header)], [true, [false, "chevron-right"]]);
                panel("notifications").bodyScroll.reveal(s.header, false);
                return hold(100);
            },
            () => {
                const s = pieces(panel("notifications"), Section).find(x => x.visible && x.folds);
                pointer.mouseMove(s.header, s.header.width / 2, s.header.height / 2);
                return waitFor(() => s.header.hovered, 2000, "the pointer on the muted section's header");
            },
            () => {
                const p = panel("notifications");
                const s = pieces(p, Section).find(x => x.visible && x.folds);
                check("fold: the pointer lights the header", foldState(s.header)[0], true);
                pointer.mouseClick(s.header, s.header.width / 2, s.header.height / 2);
                check("fold: a click opens it, its chevron down", [p.mutedOpen, s.folded, foldState(s.header)[1]], [true, false, "chevron-down"]);
                pointer.mouseMove(screen, -40, -40);
            },
            // A notification group's header: the pointer lights it and shows Mute and Clear; a
            // click opens a group of more than one entry, and only such a group
            () => scene("notifications/default"),
            () => {
                const p = panel("notifications");
                const many = p.groups.find(g => g.entries.length > 1) ?? null;
                const one = p.groups.find(g => g.entries.length === 1) ?? null;
                ok("group: one of several entries and one of one", many !== null && one !== null);
                t.before = {
                    many: many.appName,
                    one: one.appName
                };
                pointer.mouseMove(groupBox(p, many.appName), 40, Theme.groupHeaderHeight / 2);
                return waitFor(() => pieces(groupBox(p, t.before.many), IconButton).some(b => b.visible), 2000, "the pointer on the group's header");
            },
            () => {
                const p = panel("notifications");
                const box = groupBox(p, t.before.many);
                const head = pieces(box, FoldHeader)[0];
                check("group: the header lit, its chevron right", foldState(head), [true, "chevron-right"]);
                check("group: Mute and Clear show", pieces(head, IconButton).filter(b => b.visible).map(b => b.icon.name), ["bell-off", "x"]);
                pointer.mouseClick(box, 40, Theme.groupHeaderHeight / 2);
                check("group: a click opens it", p.openGroups[box.group.key], true);
                check("group: its chevron down", foldState(head)[1], "chevron-down");
                const single = groupBox(p, t.before.one);
                pointer.mouseClick(single, 40, Theme.groupHeaderHeight / 2);
                check("group: a click on a one-entry group opens nothing", p.openGroups[single.group.key] === true, false);
                ok("group: no chevron on it", foldState(pieces(single, FoldHeader)[0])[1] === null);
                pointer.mouseMove(single, 40, Theme.groupHeaderHeight / 2 + 2);
                return waitFor(() => pieces(groupBox(p, t.before.one), IconButton).some(b => b.visible), 2000, "the pointer on the one-entry group's header");
            },
            () => {
                const single = groupBox(panel("notifications"), t.before.one);
                check("group: its header shows Mute and Clear too", pieces(single, IconButton).filter(b => b.visible).length, 2);
                pointer.mouseMove(screen, -40, -40);
            },
            () => scene("notifications/muted-open"),
            () => {
                const p = panel("notifications");
                const mute = pieces(p, IconButton).find(b => b.name.startsWith("Mute Signal")) ?? null;
                check("declared: with overrides Mute works", mute?.enabled, true);
                check("declared: and says nothing more", mute?.name, "Mute Signal");
                ok("declared: Unmute works", pieces(p, Button).filter(b => b.text === "Unmute" && b.visible).every(b => b.enabled));
            },
            // The settings root: the changed count before the count
            () => scene("settings/changed-root"),
            () => {
                const p = panel("settings");
                const row = rowOf(p, m => m.id === "module:sound");
                ok("changed: the Sound group shown", row !== null);
                const changed = find(row, "changedCount");
                ok("changed: the changed count shown", changed !== null && changed.visible);
                check("changed: its number", changed?.text, "1");
                check("changed: in the accent", changed?.tone, "accent");
                const count = pieces(row, Label).find(l => l.visible && l.text === String(row.modelData.rows.length)) ?? null;
                ok("changed: the count of rows shown", count !== null);
                ok("changed: before it", count !== null && changed.mapToItem(row, 0, 0).x < count.mapToItem(row, 0, 0).x);
                const other = rowOf(p, m => m.id === "core:Island");
                ok("changed: none on an unchanged group", !find(other, "changedCount").visible);
            },
            // settings.overrides false: the notice says it is declared
            () => scene("settings/overrides-off"),
            () => {
                const n = find(panel("settings"), "notice");
                check("overrides off: the notice", [n?.visible, n?.title, n?.subtitle], [true, "Declared in settings.json", "read-only"]);
            },
            // Read-only: Copy puts the selected row on the clipboard
            () => scene("settings/declared"),
            () => {
                const p = panel("settings");
                ok("copy: read-only", p.readOnly);
                ok("copy: the notice row", find(p, "notice")?.visible === true);
                check("copy: the notice says the file is declared", [find(p, "notice").title, find(p, "notice").subtitle], ["Declared in settings.json", "read-only"]);
                p.editKey("sound.max");
                // Selected, not under the pointer
                pointer.mouseMove(screen, -40, -40);
                return waitFor(() => selectedRow(p)?.modelData.key === "sound.max" && !selectedRow(p).hovered, 3000, "sound.max selected, the pointer away");
            },
            () => {
                const p = panel("settings");
                const row = selectedRow(p);
                const copy = pieces(row, IconButton).find(b => b.visible && b.name === "Copy as JSON") ?? null;
                ok("copy: the selected row's copy button", copy !== null);
                p.lastCopy = "";
                copy?.clicked();
                check("copy: the row as JSON", p.lastCopy, JSON.stringify({
                    sound: {
                        max: Settings.valueAt("sound.max")
                    }
                }));
            },
            // Choices too wide for half the row (clipboard.pasteKeys): a
            // Chip, Enter opens its Menu, a pick sets the key; two short
            // ones (clipboard.onPick) a Segmented
            () => scene("settings/groups"),
            () => {
                const p = panel("settings");
                t.choiceKey = "clipboard.pasteKeys";
                p.editKey(t.choiceKey);
                return waitFor(() => selectedRow(p)?.modelData.key === t.choiceKey, 3000, "the key selected");
            },
            () => {
                const p = panel("settings");
                const row = selectedRow(p);
                const chip = piece(row, Chip);
                ok("choice: a Chip", chip !== null && chip.visible);
                ok("choice: no Segmented shown", !pieces(row, Segmented).some(s => s.visible));
                const short = rowOf(p, m => m.key === "clipboard.onPick");
                ok("choice: two short ones a Segmented", pieces(short, Segmented).some(s => s.visible) && !pieces(short, Chip).some(c => c.visible));
                t.focusBefore = p.Window.activeFocusItem;
                t.selectedBefore = p.selected;
                p.activate(p.results[p.selected]);
                return waitFor(() => menu().shown, 3000, "the choices' Menu");
            },
            () => {
                const p = panel("settings");
                const row = selectedRow(p);
                const choices = Settings.rules[t.choiceKey].oneOf;
                const m = menu();
                check("choice: the Menu under the chip", IslandState.menuSpec?.anchorItem === piece(row, Chip), true);
                check("choice: every choice", texts(m.items), choices.map(c => p.choiceText(c)));
                check("choice: the value checked", checked(m.items), [p.choiceText(String(Settings.valueAt(t.choiceKey)))]);
                t.choicePick = choices.find(c => c !== Settings.valueAt(t.choiceKey));
                m.pick(choices.indexOf(t.choicePick));
                return waitFor(() => !IslandState.menuShown, 3000, "the Menu closed by the pick");
            },
            () => {
                const p = panel("settings");
                check("choice: the focus back on the item that had it before the menu", [p.Window.activeFocusItem === t.focusBefore, String(p.Window.activeFocusItem)], [true, String(t.focusBefore)]);
                check("choice: the selected row stays", p.selected, t.selectedBefore);
                check("choice: a pick sets the key", Settings.valueAt(t.choiceKey), t.choicePick);
                check("choice: in overrides.json", Settings.valueIn(Settings.overrides, t.choiceKey), t.choicePick);
                Settings.resetOverride(t.choiceKey);
            },
            () => scene("settings/output-menu"),
            () => waitFor(() => menu().shown, 3000, "the monitors' Menu"),
            () => {
                const m = menu();
                const items = Array.from(m.items);
                check("choice: Largest monitor first", items[0]?.text, "Largest monitor");
                check("choice: it is checked (island.output \"\")", checked(m.items), ["Largest monitor"]);
                check("choice: one per named monitor", items.length, 1 + Quickshell.screens.filter(s => s.name !== "").length);
                IslandState.closeMenu();
            },
            // A module without a panel: its group by its first titled section
            () => {
                const p = panel("settings");
                const entries = [
                    {
                        key: "zed.enable",
                        module: "zed",
                        label: "Zed",
                        doc: ""
                    }
                ];
                const views = [
                    {
                        id: "look",
                        module: "",
                        title: "Look",
                        icon: "sun",
                        shared: true,
                        sections: [
                            {
                                module: "zed",
                                order: 1,
                                title: "",
                                icon: ""
                            },
                            {
                                module: "zed",
                                order: 2,
                                title: "Zed things",
                                icon: "zap"
                            }
                        ]
                    }
                ];
                const g = p.buildGroups(entries, views).find(x => x.id === "module:zed") ?? null;
                ok("sections: the module has a group", g !== null);
                check("sections: its section's title", g?.title, "Zed things");
                check("sections: its section's glyph", g?.icon, "zap");
                const built = Settings.build([], [
                    {
                        name: "zed",
                        prefixes: ["zed"],
                        barParts: [],
                        settings: [],
                        enableKey: "zed.enable",
                        panels: [],
                        sections: [
                            {
                                title: "Later",
                                order: 5
                            },
                            {
                                title: "",
                                order: 1
                            },
                            {
                                title: "Zed first",
                                order: 2
                            }
                        ]
                    }
                ]);
                check("sections: <name>.enable labelled by the first titled section", built.entries.find(x => x.key === "zed.enable")?.label, "Zed first");
                // Power's header: below battery.low its status line red
                return scene("power/low");
            },
            () => {
                const h = piece(panel("power"), PanelHeader);
                check("power low: the status line bad", h?.statusTone, "bad");
                check("power low: the glyph not green", Qt.colorEqual(piece(h, Icon).color, Theme.good), false);
                return scene("power/charging");
            },
            () => {
                const h = piece(panel("power"), PanelHeader);
                check("power charging: the glyph green", Qt.colorEqual(piece(h, Icon)?.color, Theme.good), true);
                check("power charging: the status line plain", h.statusTone, "");
                return scene("power/laptop");
            },
            () => {
                const h = piece(panel("power"), PanelHeader);
                check("power on battery: the status line plain", h?.statusTone, "");
                check("power on battery: the glyph not green", Qt.colorEqual(piece(h, Icon).color, Theme.good), false);
            }
        ]

        property string choiceKey: ""
        property var focusBefore: null
        property int selectedBefore: -1
        property var choicePick: null
    }

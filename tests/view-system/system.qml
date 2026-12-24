import qs.ui.controls
import qs.ui.patterns
import qs.ui.widgets

// tests/view-system, cut into the gallery shell (`root`, `body`, `screen`, `pointer` are the gallery's).
// Notifications is the gallery's fixture; Settings the real one with a scenario's settings loaded.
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

    function right(item: var, p: var): real {
        return item.mapToItem(p, item.width, 0).x;
    }

    // A fold header's state: [its hover fill shown, its chevron's name]
    function foldState(header: var): var {
        const fill = pieces(header, HoverFill)[0] ?? null;
        const chevron = pieces(header, Icon).find(i => i.visible && i.name.startsWith("chevron-")) ?? null;
        return [fill?.shown ?? null, chevron?.name ?? null];
    }

    function groupBox(p: var, app: string): var {
        return pieces(p, GroupBox).find(b => b.visible && b.group.appName === app) ?? null;
    }

    // The shown EntryRow of entry `id` (a group's or the flat list's)
    function entryRow(p: var, id: string): var {
        return pieces(p, EntryRow).find(r => r.visible && r.entry.entryId === id) ?? null;
    }

    function bottomIn(item: var, row: var): real {
        return Math.round(item.mapToItem(row, 0, item.height).y);
    }

    // A group's head row
    function groupHead(box: var): var {
        return box ? pieces(box, ItemRow)[0] ?? null : null;
    }

    // The pointer on app's group head (scrolled into view); done when its Mute and Clear show
    function pointAtGroup(app: string): var {
        const box = groupBox(panel("notifications"), app);
        panel("notifications").list.revealItem(box);
        pointer.mouseMove(box, 40, Theme.rowHeight / 2);
        return waitFor(() => groupHead(groupBox(panel("notifications"), app))?.showActions === true, 2000, `the pointer on ${app}'s group head`);
    }

    steps: [
        // An empty history: two of its two-line entries tall
        () => scene("notifications/empty"), () => {
            const e = pieces(panel("notifications"), EmptyState).find(x => x.visible) ?? null;
            check("empty: two entries tall", e ? e.implicitHeight - e.extra : null, 2 * Theme.rowHeightTall + Theme.rowGap);
        },
        // DND: thirteen steps and a morning fold into +n, the minus kept, ∞ beside them inside the panel
        () => scene("notifications/dnd-steps-many", {
                settings: {
                    notifications: {
                        dnd: {
                            steps: [5, 10, 15, 30, 45, 60, 90, 120, 180, 240, 480, 720, 1440],
                            morning: "08:00"
                        }
                    }
                }
            }), () => {
            const p = panel("notifications");
            const dnd = find(p, "dnd");
            ok("dnd: the header is there", dnd !== null);
            const row = find(dnd, "dnd-steps");
            ok("dnd: some steps folded", row.folded.length > 0, row.folded.length);
            const more = pieces(row, Chip).find(c => c.visible && c.text === "+" + row.folded.length) ?? null;
            ok("dnd: the +n chip counts them", more !== null, texts(row.folded));
            ok("dnd: the minus never folds", !row.folded.some(e => e.kind === "less"));
            ok("dnd: no ∞ among the steps", !p.dndEntries.some(e => e.text === "∞"));
            const forever = find(dnd, "dnd-forever");
            ok("dnd: ∞ shown", forever.visible && forever.text === "∞");
            ok("dnd: ∞ inside the panel", right(forever, p) <= p.width - p.padding + 0.5, `${right(forever, p)} > ${p.width - p.padding}`);
            ok("dnd: ∞ after the steps", forever.mapToItem(p, 0, 0).x >= right(row, p) - 0.5);
            // +n opens the island's menu (over the panel, not inside it)
            more.clicked();
            ok("dnd: +n opens the island's menu", IslandState.menuSpec?.anchorItem === more);
            ok("dnd: its own menu stays shut", !row.menu.shown);
            IslandState.closeMenu();
        }, () => scene("notifications/default"), () => {
            const p = panel("notifications");
            const f = p.footer;
            ok("footer: a PanelFooter", f instanceof PanelFooter, String(f));
            ok("footer: shown", f.visible);
            const n = Notifications.history.length;
            check("footer: the count", f.count, n + (n === 1 ? " notification" : " notifications"));
            const clear = pieces(f, Button).find(b => b.text === "Clear all") ?? null;
            ok("footer: Clear all in it", clear !== null && clear.visible);
            check("footer: its label on the text inset", clear ? Math.round(clear.mapToItem(f, 0, 0).x) + Theme.buttonPadding : null, Theme.rowPadding);
            ok("footer: no Clear all in the body", !pieces(p.bodyScroll, Button).some(b => b.text === "Clear all"));
            // P6: at open the first entry is the selection, unseen and closed: no actions line anywhere
            const first = entryRow(p, p.selectedId);
            check("open: the first entry selected, the fill hidden", [p.selectedIndex, p.fillShown, first?.selected], [0, false, false]);
            check("open: no entry open, no actions line", [pieces(p, EntryRow).filter(e => e.open).length, pieces(p, FoldRow, "actions").length], [0, 0]);
            check("open: the first entry's body on one line, the row two lines high", [first?.subtitleLines, first?.height], [1, Theme.rowHeightTall]);
            // A key shows the selection and opens it (the first press moves nothing)
            pointer.keyClick(Qt.Key_Down);
            return waitFor(() => pieces(p, FoldRow, "actions").length === 1, 3000, "the first entry open after a key");
        }, () => {
            const p = panel("notifications");
            const first = entryRow(p, p.selectedId);
            check("key: the first entry open with its fill", [p.selectedIndex, first?.open, first?.selected, first?.subtitleLines], [0, true, true, 4]);
            const acts = pieces(p, FoldRow, "actions");
            ok("actions: the entry's +n opens the island's menu", acts.length === 1 && acts.every(r => r.menuHost === IslandState), acts.length);
        },
        // P6: the pointer shows the fill and the × only; a click selects and opens
        () => scene("notifications/default"), () => {
            const p = panel("notifications");
            const second = entryRow(p, p.shownEntries[1].entryId);
            t.before = {
                second: second.entry.entryId
            };
            pointer.mouseMove(second, second.width / 2, Theme.rowHeight / 2);
            return waitFor(() => entryRow(p, t.before.second)?.hovered === true, 2000, "the pointer on the second entry");
        }, () => {
            const p = panel("notifications");
            const second = entryRow(p, t.before.second);
            check("hover: the fill and the ×, nothing opens", [second.hoverShown, second.showActions, pieces(p, EntryRow).filter(e => e.open).length], [true, true, 0]);
            pointer.mouseClick(second, second.width / 2, Theme.rowHeight / 2);
            return waitFor(() => entryRow(p, t.before.second)?.open === true, 3000, "the clicked entry open");
        }, () => {
            const p = panel("notifications");
            check("click: the clicked entry selected and open, no other", [p.selectedId, pieces(p, EntryRow).filter(e => e.open).map(e => e.entry.entryId)], [t.before.second, [t.before.second]]);
            pointer.mouseMove(screen, -40, -40);
        },
        // selected-second: the second open, the first closed
        () => scene("notifications/selected-second"), () => {
            const p = panel("notifications");
            const open = pieces(p, EntryRow).filter(e => e.visible && e.open).map(e => e.entry.entryId);
            check("selected-second: only the second open", open, [p.shownEntries[1].entryId]);
            check("selected-second: the first closed", entryRow(p, p.shownEntries[0].entryId)?.height, Theme.rowHeightTall);
        },
        // A selected entry's actions: the default one first and primary, else the app's first (as on the peek)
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
            }), () => {
            const p = panel("notifications");
            p.fillShown = true;
            return waitFor(() => pieces(p, FoldRow, "actions").length === 1, 3000, "the first entry open");
        }, () => hold(100), () => {
            const p = panel("notifications");
            const shownButtons = () => pieces(p, FoldRow, "actions").filter(r => r.visible).reduce((all, r) => all.concat(pieces(r, Button).filter(b => b.visible)), []).sort((a, b) => a.mapToItem(null, 0, 0).x - b.mapToItem(null, 0, 0).x).map(b => [b.text, b.kind]);
            check("actions: the default first and primary", shownButtons(), [["Open", "primary"], ["Reply", "secondary"]]);
            p.selectAt(1);
            return hold(300);
        }, () => {
            const p = panel("notifications");
            const shownButtons = pieces(p, FoldRow, "actions").filter(r => r.visible).reduce((all, r) => all.concat(pieces(r, Button).filter(b => b.visible)), []).sort((a, b) => a.mapToItem(null, 0, 0).x - b.mapToItem(null, 0, 0).x).map(b => [b.text, b.kind]);
            check("actions: without a default the first primary", shownButtons, [["Mark as read", "primary"], ["Later", "secondary"]]);
        }, () => scene("notifications/empty"), () => {
            const p = panel("notifications");
            ok("footer: none while empty", !p.footer.visible);
            check("footer: no room taken", p.footerRoom, 0);
        }, () => scene("notifications/muted-open-many"), () => {
            const p = panel("notifications");
            const labels = pieces(p, Label);
            const key = labels.find(l => l.text === "com.example.UnknownTool") ?? null;
            ok("muted: the unknown key shows", key !== null && key.visible);
            check("muted: in the mono font", key?.font.family, Theme.monoFont);
            const known = labels.find(l => l.text === "Thunderbird" && l.visible && l.font.family === Theme.font) ?? null;
            ok("muted: a named app in the body font", known !== null);
        }, () => scene("notifications/muted-declared"), () => pointAtGroup("Signal"), () => {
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
        // The cards a ListBox of GroupBoxes, groupGap apart, taking the body's room
        () => scene("notifications/many"), () => {
            const p = panel("notifications");
            const f = p.list;
            const boxes = pieces(f.contentItem, GroupBox).filter(b => b.visible).sort((a, b) => a.y - b.y);
            ok("cards: a list of Boxes", p.grouped && f.kind === "boxes" && boxes.length > 2, [p.grouped, f.kind, boxes.length]);
            check("cards: groupGap apart", Math.round(boxes[1].y - boxes[0].y - boxes[0].height), Theme.groupGap);
            ok("cards: the list scrolls, the body doesn't", f.scrolls && !p.bodyScroll.scrolls, [f.scrolls, p.bodyScroll.scrolls]);
            // The selection in view with its card's padding; a move keeps Theme.scrollAhead rows past it
            ok("reveal: grouped, a card's padding under each entry", p.boxInset > 0, p.boxInset);
            p.selectAt(5);
            return hold(300);
        }, () => {
            const p = panel("notifications");
            const f = p.list;
            const r = p.selectedRow;
            const bottom = r.mapToItem(f.contentItem, 0, 0).y + r.height;
            ok("reveal: the list moved to the entry", f.contentY > f.originY, [f.contentY, f.originY]);
            check("reveal: the whole entry and its card's padding at the lower edge", Math.round(f.contentY + f.height - bottom), p.boxInset);
            p.moveBy(1);
            return hold(300);
        }, () => {
            const p = panel("notifications");
            const f = p.list;
            const r = p.selectedRow;
            const bottom = r.mapToItem(f.contentItem, 0, 0).y + r.height;
            const max = f.originY + f.contentHeight - f.height;
            ok("reveal: a move: the list not at its end", f.contentY < max - 0.5, [f.contentY, max]);
            check("reveal: a move: the padding and scrollAhead tall rows under it", Math.round(f.contentY + f.height - bottom), Math.round(p.boxInset + Theme.scrollAhead * (Theme.rowHeightTall + Theme.rowGap)));
            p.selectAt(0);
            return hold(300);
        }, () => {
            const p = panel("notifications");
            const f = p.list;
            check("reveal: the first entry: the list at its top", f.contentY, f.originY);
            // The first entry's row in view, its card's head cut: the list still goes to its top
            p.selectAt(1);
            f.contentY = f.originY + Theme.rowHeight / 2;
            p.selectAt(0);
            return hold(300);
        }, () => {
            const p = panel("notifications");
            const f = p.list;
            check("reveal: the first entry shown: the list at its top, its card's head too", f.contentY, f.originY);
            // An entry the list has no row for yet: the list goes to it, then shows it whole
            t.before = {
                cache: f.cacheBuffer
            };
            f.cacheBuffer = 0;
            p.selectAt(p.shownEntries.length - 1);
            return waitFor(() => p.selectedRow?.entry.entryId === p.selectedId && inView(f, p.selectedRow), 3000, "the last entry made and in view");
        }, () => {
            const p = panel("notifications");
            ok("reveal: an entry without a row yet: made and in view", p.selectedRow?.entry.entryId === p.selectedId && inView(p.list, p.selectedRow), [p.list.contentY, p.selectedRow?.entry.entryId]);
            p.list.cacheBuffer = t.before.cache;
        }, () => scene("notifications/muted"), () => {
            const s = pieces(panel("notifications"), Section).find(x => x.visible && x.folds) ?? null;
            ok("fold: the muted section folds", s !== null);
            check("fold: closed, its chevron right", [s.folded, foldState(s.header)], [true, [false, "chevron-right"]]);
            panel("notifications").bodyScroll.reveal(s.header, false);
            return hold(100);
        }, () => {
            const s = pieces(panel("notifications"), Section).find(x => x.visible && x.folds);
            pointer.mouseMove(s.header, s.header.width / 2, s.header.height / 2);
            return waitFor(() => s.header.hovered, 2000, "the pointer on the muted section's header");
        }, () => {
            const p = panel("notifications");
            const s = pieces(p, Section).find(x => x.visible && x.folds);
            check("fold: the pointer lights the header", foldState(s.header)[0], true);
            pointer.mouseClick(s.header, s.header.width / 2, s.header.height / 2);
            check("fold: a click opens it, its chevron down", [p.mutedOpen, s.folded, foldState(s.header)[1]], [true, false, "chevron-down"]);
            pointer.mouseMove(screen, -40, -40);
        },
        // An entry a two-line ItemRow; opened, its actions line groupGap under its body, a control high, the row
        // rowInset under it; the pointer shows the × in place of the age, nothing more
        () => scene("notifications/default"), () => {
            const p = panel("notifications");
            p.fillShown = true;
            p.selectAt(0);
            return waitFor(() => entryRow(p, p.selectedId)?.actionLine !== null && pieces(entryRow(p, p.selectedId), FoldRow, "actions").length === 1, 3000, "the first entry open");
        }, () => hold(100), () => {
            const p = panel("notifications");
            const r = entryRow(p, p.selectedId);
            ok("entry: an ItemRow of two lines", r instanceof ItemRow && r.lines === 2, r?.lines);
            const body = pieces(r, Label).find(l => l.visible && l.text === r.subtitle) ?? null;
            const line = pieces(r, FoldRow, "actions")[0] ?? null;
            check("entry: its body StyledText, its summary plain", [body?.textFormat, pieces(r, Label).find(l => l.text === r.title)?.textFormat], [Text.StyledText, Text.PlainText]);
            check("entry: open, the actions line groupGap under the body, a control high", body && line ? [Math.round(line.mapToItem(r, 0, 0).y) - bottomIn(body, r), Math.round(line.height)] : null, [Theme.groupGap, Theme.controlHeight]);
            check("entry: the row ends rowInset under its actions line", line ? Math.round(r.height) - bottomIn(line, r) : null, Theme.rowInset);
            const closed = pieces(p, EntryRow).filter(e => e.visible && e !== r && e.entry.progress < 0);
            ok("entry: a closed one two lines high", closed.length > 0 && closed.every(e => e.height === Theme.rowHeightTall), closed.map(e => e.height));
            const age = pieces(r, Label).find(l => l.visible && /^\d+[mhd]$|^now$/.test(l.text)) ?? null;
            ok("entry: open and not under the pointer, the age and no ×", age !== null && !r.showActions, [age?.text, r.showActions]);
            t.before = {
                other: closed[0].entry.entryId
            };
            const other = closed[0];
            pointer.mouseMove(other, other.width / 2, Theme.rowHeight / 2);
            return waitFor(() => entryRow(p, t.before.other)?.hovered === true, 2000, "the pointer on a closed entry");
        }, () => {
            const p = panel("notifications");
            const r = entryRow(p, t.before.other);
            check("entry: under the pointer, the × in place of the age", [r.showActions, pieces(r, IconButton).filter(b => b.visible && b.opacity > 0).map(b => b.name)], [true, ["Dismiss"]]);
            check("entry: under the pointer, no actions line, still two lines", [r.actionLine, r.height], [null, Theme.rowHeightTall]);
            pointer.mouseMove(screen, -40, -40);
        },
        // A group header lights and shows Mute and Clear; a click opens only a group of more than one
        () => scene("notifications/default"), () => {
            const p = panel("notifications");
            const many = p.groups.find(g => g.entries.length > 1) ?? null;
            const one = p.groups.find(g => g.entries.length === 1) ?? null;
            ok("group: one of several entries and one of one", many !== null && one !== null);
            t.before = {
                many: many.appName,
                one: one.appName
            };
            return pointAtGroup(many.appName);
        }, () => {
            const p = panel("notifications");
            const box = groupBox(p, t.before.many);
            const head = groupHead(box);
            check("group: its head a one-line row at the box's top", [head?.height, head?.mapToItem(box, 0, 0).y], [Theme.rowHeight, 0]);
            check("group: the head unlit (the box marks it), its chevron right", foldState(head), [false, "chevron-right"]);
            check("group: Mute and Clear show", pieces(head, IconButton).filter(b => b.visible).map(b => b.icon.name), ["bell-off", "x"]);
            pointer.mouseClick(box, 40, Theme.rowHeight / 2);
            check("group: a click opens it", p.openGroups[box.group.key], true);
            check("group: its chevron down", foldState(head)[1], "chevron-down");
            const single = groupBox(p, t.before.one);
            pointer.mouseClick(single, 40, Theme.rowHeight / 2);
            check("group: a click on a one-entry group opens nothing", p.openGroups[single.group.key] === true, false);
            ok("group: no chevron on it", foldState(groupHead(single))[1] === null);
            return pointAtGroup(t.before.one);
        }, () => {
            const single = groupBox(panel("notifications"), t.before.one);
            check("group: its head shows Mute and Clear too", pieces(groupHead(single), IconButton).filter(b => b.visible).map(b => b.icon.name), ["bell-off", "x"]);
            pointer.mouseMove(screen, -40, -40);
        }, () => scene("notifications/muted-open"), () => pointAtGroup("Signal"), () => {
            const p = panel("notifications");
            const mute = pieces(p, IconButton).find(b => b.name.startsWith("Mute Signal")) ?? null;
            check("declared: with overrides Mute works", mute?.enabled, true);
            check("declared: and says nothing more", mute?.name, "Mute Signal");
            ok("declared: Unmute works", pieces(p, Button).filter(b => b.text === "Unmute" && b.visible).every(b => b.enabled));
        }, () => scene("settings/changed-root"), () => {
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
        }, () => scene("settings/overrides-off"), () => {
            const n = find(panel("settings"), "notice");
            check("overrides off: the notice", [n?.visible, n?.title, n?.subtitle], [true, "Declared in settings.json", "read-only"]);
        }, () => scene("settings/declared"), () => {
            const p = panel("settings");
            ok("copy: read-only", p.readOnly);
            ok("copy: the notice row", find(p, "notice")?.visible === true);
            check("copy: the notice says the file is declared", [find(p, "notice").title, find(p, "notice").subtitle], ["Declared in settings.json", "read-only"]);
            p.editKey("sound.max");
            // Selected, not under the pointer
            pointer.mouseMove(screen, -40, -40);
            return waitFor(() => selectedRow(p)?.modelData.key === "sound.max" && !selectedRow(p).hovered, 3000, "sound.max selected, the pointer away");
        }, () => {
            const p = panel("settings");
            const row = selectedRow(p);
            const copy = pieces(row, IconButton).find(b => b.visible && b.name === "Copy as JSON") ?? null;
            ok("copy: the selected row's copy button", copy !== null);
            const value = pieces(row, Label).find(l => l.objectName === "readOnlyValue") ?? null;
            check("copy: the value at the end as body text, no control", [value?.visible, value?.text, value?.role, pieces(row, Stepper).length], [true, p.valueText(row.modelData), "body", 0]);
            p.lastCopy = "";
            copy?.clicked();
            check("copy: the row as JSON", p.lastCopy, JSON.stringify({
                sound: {
                    max: Settings.valueAt("sound.max")
                }
            }));
        },
        // Choices too wide for half the row (clipboard.pasteKeys) are a Chip; two short ones a Segmented
        () => scene("settings/groups"), () => {
            const p = panel("settings");
            t.choiceKey = "clipboard.pasteKeys";
            p.editKey(t.choiceKey);
            return waitFor(() => selectedRow(p)?.modelData.key === t.choiceKey, 3000, "the key selected");
        }, () => {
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
        }, () => {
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
        }, () => {
            const p = panel("settings");
            check("choice: the focus back on the item that had it before the menu", [p.Window.activeFocusItem === t.focusBefore, String(p.Window.activeFocusItem)], [true, String(t.focusBefore)]);
            check("choice: the selected row stays", p.selected, t.selectedBefore);
            check("choice: a pick sets the key", Settings.valueAt(t.choiceKey), t.choicePick);
            check("choice: in overrides.json", Settings.valueIn(Settings.overrides, t.choiceKey), t.choicePick);
            Settings.resetOverride(t.choiceKey);
        }, () => scene("settings/output-menu"), () => waitFor(() => menu().shown, 3000, "the monitors' Menu"), () => {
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
            return scene("power/low");
        }, () => {
            const h = piece(panel("power"), PanelHeader);
            check("power low: the status line bad", h?.statusTone, "bad");
            check("power low: the glyph not green", Qt.colorEqual(piece(h, Icon).color, Theme.good), false);
            return scene("power/charging");
        }, () => {
            const h = piece(panel("power"), PanelHeader);
            check("power charging: the glyph green", Qt.colorEqual(piece(h, Icon)?.color, Theme.good), true);
            check("power charging: the status line plain", h.statusTone, "");
            return scene("power/laptop");
        }, () => {
            const h = piece(panel("power"), PanelHeader);
            check("power on battery: the status line plain", h?.statusTone, "");
            check("power on battery: the glyph not green", Qt.colorEqual(piece(h, Icon).color, Theme.good), false);
            const profiles = pieces(panel("power"), Segmented).find(s => s.visible) ?? null;
            check("power: the profiles alone on a line of the body, the form size like Network's tabs", profiles?.height, Theme.formHeight);
            // TileGrid: the switcher spans the line, the tiles lineGap apart groupGap under it
            const grid = piece(panel("power"), TileGrid);
            check("power: the profiles span the line", profiles?.width, grid?.width);
            const tiles = pieces(grid, Tile).filter(x => x.visible).sort((a, b) => a.mapToItem(null, 0, 0).x - b.mapToItem(null, 0, 0).x);
            check("power: the tiles lineGap apart", tiles.slice(1).map((x, i) => Math.round(x.mapToItem(null, 0, 0).x - tiles[i].mapToItem(null, tiles[i].width, 0).x)), tiles.slice(1).map(() => Theme.lineGap));
            check("power: the tiles groupGap under the profiles", Math.round(tiles[0].mapToItem(null, 0, 0).y - profiles.mapToItem(null, 0, profiles.height).y), Theme.groupGap);
            check("power: the tiles share the line", Math.round(tiles[tiles.length - 1].mapToItem(grid, tiles[tiles.length - 1].width, 0).x), Math.round(grid.width));
        }]

    property string choiceKey: ""
    property var focusBefore: null
    property int selectedBefore: -1
    property var choicePick: null
}

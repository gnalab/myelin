import qs.ui.controls
import qs.island.surfaces
import qs.ui.patterns
import qs.ui.widgets

    // tests/view-bar, cut into the gallery shell (`root`, `body`, `screen`, `pointer` are the gallery's).
    // Tray is the gallery's fake: `calls` lists what items and entries were asked.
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
            ok(`${what}: barGap before the centre`, c[0] - l[1] >= Theme.barGap - 0.5, [c[0] - l[1], Theme.barGap]);
            ok(`${what}: barGap after the centre`, r[0] - c[1] >= Theme.barGap - 0.5, [r[0] - c[1], Theme.barGap]);
            ok(`${what}: the bar within its limit`, bar().width <= Theme.barMaxWidth + 0.5, [bar().width, Theme.barMaxWidth]);
        }

        // Every gap between two shown parts of a zone: barGap, and barGap on either side of a status divider
        // between them (a VRule). Returns how many dividers it measured.
        function partGapsOk(what: string): int {
            let rules = 0;
            for (const z of zones()) {
                const slots = z.slotList.filter(s => s.shown).sort((a, b) => span(a)[0] - span(b)[0]);
                for (let i = 1; i < slots.length; i++) {
                    const before = span(slots[i - 1].part), after = span(slots[i].part);
                    const rule = find(slots[i], it => it instanceof VRule && it.visible);
                    const name = `${what}: ${slots[i - 1].modelData} to ${slots[i].modelData}`;
                    if (rule === null) {
                        check(`${name}: barGap`, Math.round(after[0] - before[1]), Theme.barGap);
                        continue;
                    }
                    rules++;
                    const line = span(rule);
                    check(`${name}: barGap, the divider, barGap`, [Math.round(line[0] - before[1]), line[1] - line[0], Math.round(after[0] - line[1])], [Theme.barGap, 1, Theme.barGap]);
                    check(`${name}: the divider statusDividerHeight tall`, rule.height, Theme.statusDividerHeight);
                }
            }
            return rules;
        }

        // A bar part's hit area: Theme.hitMargin past its right edge counts, beyond it doesn't
        function hitAt(part: var, dx: real): var {
            pointer.mouseMove(part, part.width + dx, part.height / 2);
            return hold(100);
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
            // A tray item asking for attention: one dot, centred rowGap under it; behind +n the chip's
            () => scene("bar/tray-attention"),
            () => {
                const dots = findAll(bar(), it => it instanceof AttentionDot && it.visible);
                const d = dots[0] ?? null;
                const mark = d?.under ?? null;
                check("attention: one dot under an item", [dots.length, mark !== null], [1, true]);
                if (d === null || mark === null)
                    return;
                const at = d.mapToItem(mark, 0, 0);
                check("attention: centred rowGap under it, its size", [Math.round(at.x + d.width / 2 - mark.width / 2), Math.round(at.y - mark.height), d.width, d.height], [0, Theme.rowGap, Theme.attentionDot, Theme.attentionDot]);
            },
            () => scene("bar/tray-attention-hidden"),
            () => {
                const dots = findAll(bar(), it => it instanceof AttentionDot && it.visible);
                const chip = dots[0]?.under ?? null;
                check("attention hidden: the +n chip's dot", [dots.length, chip?.text ?? null], [1, "+6"]);
                if (chip !== null)
                    check("attention hidden: rowGap under the chip", Math.round(dots[0].mapToItem(chip, 0, 0).y - chip.height), Theme.rowGap);
            },
            // One gap between parts in every zone, the status divider standing in it
            () => scene("bar/everything"),
            () => {
                ok("everything: the battery's divider measured", partGapsOk("everything") > 0, null);
            },
            // A bar part's hover and tap reach Theme.hitMargin around it (BarPart's BarHit)
            () => scene("bar/battery"),
            () => hitAt(find(bar(), it => typeof it.fact === "function"), Theme.hitMargin - 1),
            () => {
                const part = find(bar(), it => typeof it.fact === "function");
                check("hit area: hovered hitMargin past the part", part.hovered, true);
                return hitAt(part, Theme.hitMargin + 2);
            },
            () => {
                const part = find(bar(), it => typeof it.fact === "function");
                check("hit area: not beyond it", part.hovered, false);
                const glyph = find(part, it => it instanceof Icon && it.visible);
                const level = find(part, it => it instanceof Text && it.visible);
                check("battery: lineGap between the glyph and its level", Math.round(span(level)[0] - span(glyph)[1]), Theme.lineGap);
            },
            // At the bar's limit the tray folds first (bar/everything-max: then the clock fits)
            () => scene("bar/everything-max"),
            () => {
                partGapsOk("everything-max");
                gapsOk("everything-max");
                ok("everything-max: the clock whole", clockLabel()?.truncated === false, clockLabel()?.truncated);
            },
            // Narrower: the tray gives up an icon, the clock stays whole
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
                const centre = sides().centre;
                const need = 2 * (bar().sideBudget + Theme.barPadding) + centre.implicitWidth + 2 * Theme.barGap;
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
            // Tray in the centre, a clock twice as long: the tray folds all the way, then the clock elides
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
                const centre = sides().centre;
                const c = drawn(centre);
                const mid = bar().width / 2;
                ok("tray in the centre, narrow: the centre within its room", c[0] >= mid - centre.room / 2 - 0.5 && c[1] <= mid + centre.room / 2 + 0.5, [c, mid, centre.room]);
            },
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
                // The glyph iconMedium; the count a Badge: lineGap past the glyph's right edge, badgeRise over its
                // top, badgeSize high, its text in the badge role
                const glyph = find(it, c => c instanceof Icon);
                const badge = find(it, c => c instanceof Badge);
                const g = glyph.mapToItem(it, 0, 0), b = badge.mapToItem(it, 0, 0);
                const label = find(badge, c => c instanceof Text);
                check("dock: the glyph iconMedium", [glyph.width, glyph.height], [Theme.iconMedium, Theme.iconMedium]);
                check("badge: lineGap past the glyph, badgeRise over it, badgeSize high", [Math.round(b.x + badge.width - g.x - glyph.width), Math.round(g.y - b.y), badge.height], [Theme.lineGap, Theme.badgeRise, Theme.badgeSize]);
                check("badge: the badge role", [label?.role, label?.font.pixelSize, label?.text], ["badge", Theme.textRoles.badge.size, String(Notifications.unread)]);
                // Between two sections a VRule, dockGroupGap on either side, dockDividerHeight tall
                const rules = findAll(body.item, c => c instanceof VRule && c.visible && c.standsIn === "dock");
                ok("dock: a VRule between sections", rules.length > 0, rules.length);
                const r = rules[0];
                const icons = findAll(body.item, c => c.discShown !== undefined && c.visible).map(c => [c.mapToItem(null, 0, 0).x, c.mapToItem(null, c.width, 0).x]);
                const rx = r.mapToItem(null, 0, 0).x;
                const before = Math.max(...icons.filter(x => x[1] <= rx + 0.5).map(x => x[1]));
                const after = Math.min(...icons.filter(x => x[0] >= rx + 0.5).map(x => x[0]));
                check("dock: dockGroupGap, the rule, dockGroupGap", [Math.round(rx - before), r.width, Math.round(after - rx - r.width), r.height], [Theme.dockGroupGap, 1, Theme.dockGroupGap, Theme.dockDividerHeight]);
                // The bar's dots by their place: bar sizes
                const dots = find(bar(), c => c instanceof WorkspaceDots);
                const drawn = findAll(dots, c => c.modelData !== undefined && c.width !== undefined && c.visible);
                const active = drawn.find(c => c.modelData.active), idle = drawn.find(c => !c.modelData.active);
                check("bar dots: their place's sizes", [dots.place, idle?.height, idle?.width, active?.width, dots.spacing], ["bar", Theme.barDotSize, Theme.barDotSize, Theme.barDotActiveWidth, Theme.barDotSpacing]);
                // The pointer within dotHitMargin of the dots points at the nearest
                pointer.mouseMove(dots, 1 - Theme.dotHitMargin, dots.height / 2);
                return hold(100);
            },
            () => {
                const dots = find(bar(), c => c instanceof WorkspaceDots);
                check("bar dots: dotHitMargin before the first still points at it", dots.pointed, 0);
                pointer.mouseMove(dots, -Theme.dotHitMargin - 2, dots.height / 2);
                return hold(100);
            },
            () => {
                check("bar dots: beyond it at none", find(bar(), c => c instanceof WorkspaceDots).pointed, -1);
            },
            // The rest notch's dots by their place: rest sizes, unscaled
            () => scene("rest/default"),
            () => {
                const dots = find(body.item, c => c instanceof WorkspaceDots && c.visible && c.place === "rest");
                const drawn = findAll(dots, c => c.modelData !== undefined && c.width !== undefined && c.visible);
                const active = drawn.find(c => c.modelData.active), idle = drawn.find(c => !c.modelData.active);
                check("rest dots: their place's sizes", [idle?.height, idle?.width, active?.width, dots?.spacing], [Theme.restDotSize, Theme.restDotSize, Theme.restDotActiveWidth, Theme.restDotSpacing]);
            },
            // Long actions: the row's own line under the texts (where an action line stands), at the text column,
            // primary first; the sheet grows with its row
            () => scene("peek/notification-hover-long-actions"),
            () => {
                const p = peek();
                const b = buttons();
                check("long actions: below the lines", p.slotBelow, true);
                check("long actions: the buttons", b.map(x => [x.text, x.kind]), [["Mark as read", "primary"], ["Remind me in an hour", "secondary"]]);
                const title = find(p, it => it instanceof Text && it.text.startsWith("Thunderbird") && it.visible);
                const line = find(p, it => it instanceof Text && it.visible && it !== title && it.text !== "" && it.mapToItem(p, 0, 0).y > title.mapToItem(p, 0, 0).y);
                const tx = title.mapToItem(null, 0, 0);
                const bx = b[0].mapToItem(null, 0, 0);
                ok("long actions: at the text column", Math.abs(bx.x - tx.x) <= 0.5, [bx.x, tx.x]);
                check("long actions: groupGap under the second line", Math.round(bx.y - line.mapToItem(null, 0, line.height).y), Theme.groupGap);
                ok("long actions: the title whole again", title.truncated === false, title.text);
                const row = piece(p, ItemRow);
                check("long actions: the sheet as high as its grown row", [p.implicitHeight, row.implicitHeight > Theme.rowHeightTall], [row.implicitHeight, true]);
            },
            // Short ones in the row's end slot, primary last (nearest the edge, the row inset from it)
            () => scene("peek/notification-hover"),
            () => {
                const p = peek();
                const b = buttons();
                check("short actions: beside the lines", p.slotBelow, false);
                check("short actions: the primary last", b.map(x => [x.text, x.kind]), [["Reply", "secondary"], ["Open", "primary"]]);
                check("short actions: the last at the row inset", Math.round(p.width - b[1].mapToItem(p, b[1].width, 0).x), Theme.rowPadding);
                check("short actions: the sheet keeps the row's height", p.implicitHeight, Theme.rowHeightTall);
                check("short actions: the row doesn't light under the pointer", piece(p, ItemRow).hoverShown, false);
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
            // A notification peek is a sheet holding a two-line row: the row's height, its lead box on the row
            // inset, the picture the row's lead, the row's text roles, the panel's radius
            () => scene("peek/notification"),
            () => {
                const p = peek();
                const row = piece(p, ItemRow);
                const icon = piece(row, NotificationIcon);
                const lead = icon.mapToItem(p, 0, 0);
                check("notification: a two-line row, the sheet as high", [row?.lines, p.height, row?.height], [2, Theme.rowHeightTall, Theme.rowHeightTall]);
                check("notification: the lead box on the row inset, rowIconSize", [Math.round(lead.x), icon.width, icon.height], [Theme.rowPadding, Theme.rowIconSize, Theme.rowIconSize]);
                const texts = findAll(row, it => it instanceof Text && it.visible && it.text !== "");
                check("notification: the row's roles, plain text", texts.map(l => [l.role, l.textFormat]), [["body", Text.PlainText], ["secondary", Text.PlainText]]);
                check("notification: the panel's radius", p.radius, Theme.panelRadius);
            },
            // The row takes no click: a click opens the entry in the notifications panel, a right click dismisses
            () => scene("peek/notification"),
            () => {
                const row = piece(peek(), ItemRow);
                pointer.mouseClick(row, row.width / 2, row.height / 2);
                return waitFor(() => IslandState.mode === "notifications", 3000, "the click opening the notifications");
            },
            () => scene("peek/notification"),
            () => {
                const row = piece(peek(), ItemRow);
                pointer.mouseClick(row, row.width / 2, row.height / 2, Qt.RightButton);
                return waitFor(() => IslandState.mode !== "peek", 3000, "the right click dismissing");
            },
            () => {
                check("right click: dismissed, not opened", IslandState.mode, "rest");
            },
            // A progress in the end slot: a Track trackWidth long
            () => scene("peek/notification-progress"),
            () => {
                const track = pieces(peek(), Track).find(x => x.visible) ?? null;
                check("progress: in the end slot, trackWidth", [track !== null, track?.width, Math.round(peek().width - track?.mapToItem(peek(), track.width, 0).x)], [true, Theme.trackWidth, Theme.rowPadding]);
            },
            // The summary's title and the pairing code in tabular digits
            () => scene("peek/summary"),
            () => {
                const title = find(piece(peek(), ItemRow), it => it instanceof Text && it.visible && it.role === "body");
                check("summary: the title tabular", title?.tabular, true);
            },
            // The pairing answers in the end slot, the primary last; a code shown: Cancel alone
            () => scene("peek/pairing-confirm"),
            () => hold(700),
            () => {
                const sub = find(piece(peek(), ItemRow), it => it instanceof Text && it.visible && it.role === "secondary");
                check("pairing: the code line tabular, styled", [sub?.tabular, sub?.textFormat], [true, Text.StyledText]);
                check("pairing confirm: Reject, Pair", buttons().map(x => [x.text, x.kind]), [["Reject", "secondary"], ["Pair", "primary"]]);
            },
            () => scene("peek/pairing-authorize"),
            () => {
                check("pairing authorize: Reject, Allow", buttons().map(x => [x.text, x.kind]), [["Reject", "secondary"], ["Allow", "primary"]]);
            },
            () => scene("peek/pairing-display"),
            () => {
                check("pairing display: Cancel alone", buttons().map(x => x.text), ["Cancel"]);
            },
            // A notch up ends a peek (touchpad steps add up, natural scrolling too), a notch down doesn't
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
            // A level peek's row shows the level, it takes no typing; the sheet is its height, its lead box on the
            // row inset
            () => scene("peek/volume"),
            () => {
                const lr = piece(peek(), LevelRow);
                check("volume: a level row without typing", [lr !== null, lr?.typing], [true, false]);
                const glyph = findAll(lr, it => it instanceof Icon && it.visible)[0] ?? null;
                const box = glyph?.parent ?? null;
                check("volume: the sheet a row high, the lead box on the row inset", [peek().height, Math.round(box?.mapToItem(peek(), 0, 0).x ?? -1), box?.width], [Theme.rowHeight, Theme.rowPadding, Theme.rowIconSize]);
                check("volume: the panel's radius", peek().radius, Theme.panelRadius);
            },
            () => scene("peek/output"),
            () => {
                const lr = piece(peek(), LevelRow);
                check("output: both fit, nothing drops", lr.labelDrops, false);
            },
            // Over a fullscreen window a normal notification waits, a critical one peeks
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
                // Hidden by the user: at rest only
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
                const drawnIcon = (r, name) => findAll(r, it => it instanceof Icon && it.name === name && it.visible).length > 0;
                check("menu: a check drawn on Notify only", rows.map(r => drawnIcon(r, "check")), [false, false, false, true, false, false, false]);
                check("menu: › on Devices", rows.map(r => drawnIcon(r, "chevron-right")), [false, false, false, false, false, false, true]);
                check("menu: nothing asked yet", trayCalls("triggered"), []);
                ok("menu: the island's menu has the keyboard", m.activeFocus, m.activeFocus);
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
                // Entries that come late, after another menu opened, don't take its place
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
            // A tray menu over a pointer-opened bar takes the keyboard (Focus brings it over from the
            // output that had it) and gives it back on close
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
                // Inside its hit margin (BarHit), left of the icon
                pointer.mouseClick(icon, 1 - Theme.hitMargin, icon.height / 2, Qt.RightButton);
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

import qs.ui.patterns

    // tests/frame, cut into the gallery shell (`root`, `body` and `screen` are the gallery's)
    GalleryRunner {
        id: t

        property var made: null
        property var shared: null
        // Measures taken in one step, read in the next
        property var before: ({})

        prefix: "frame: "
        gallery: root
        body: body
        pointer: pointer

        function clamp(p: var): real {
            return Math.max(Theme.panelMinHeight, Math.min(p.naturalHeight, Theme.panelMaxHeight));
        }

        // The key help's rows as one line: a heading as "#<title>"
        function helpLine(p: var): string {
            return p.helpRows.map(r => r.title !== undefined ? "#" + r.title : r.keys).join(",");
        }

        // The stop of `shared` that holds the keyboard ("none")
        function focusedStop(): string {
            const f = screen.Window.activeFocusItem;
            return f?.objectName.startsWith("stop") ? f.objectName : "none";
        }

        // A full panel: exactly the maximum, its parts adding up to it (not cut by the clamp)
        function full(p: var): bool {
            return p.implicitHeight === Theme.panelMaxHeight && Math.abs(p.naturalHeight - Theme.panelMaxHeight) < 0.01;
        }

        // The floor of a list: two rows and a half, by its own rows
        function floorOf(l: var): real {
            return 2 * (l.rowHeight + l.spacing) + l.rowHeight / 2;
        }

        function count(n: int): var {
            return Array.from({
                length: n
            }, (_, i) => i);
        }

        // The ScrollLane of `flick` under `under`
        function laneOf(under: var, flick: var): var {
            return pieces(under, ScrollLane).find(b => b.flick === flick) ?? null;
        }

        // What the body's other parts leave its lists
        function freeOf(p: var): real {
            const lists = [p.list, p.tall, p.boxes].filter(l => l.visible);
            return p.bodyRoom - (p.bodyScroll.contentHeight - lists.reduce((a, l) => a + l.height, 0));
        }

        // Panel `p`'s header edge: [the body's first group's top, panelPadding + the header + groupGap, the
        // hairlines on the header's bottom pixel row, the Dividers above the first group]
        function headerEdge(p: var): var {
            const h = p.header;
            const top = p.bodyScroll.groups[0].mapToItem(p, 0, 0).y;
            const lines = pieces(h, Hairline).filter(l => l.visible && Math.round(l.mapToItem(h, 0, 0).y + l.height) === Math.round(h.height)).length;
            const above = pieces(p.bodyScroll, Divider).filter(d => d.visible && d.mapToItem(p, 0, 0).y < top).length;
            return [Math.round(top), Math.round(p.padding + h.height + Theme.groupGap), lines, above];
        }

        // Panel `p` whose body shows nothing: [hairlines shown in the header, headerRoom - header height, the
        // panel's natural height - (2 * padding + header height)]
        function bareHeader(p: var): var {
            const h = p.header;
            return [pieces(h, Hairline).filter(l => l.visible).length, Math.round(p.headerRoom - h.height), Math.round(p.naturalHeight - 2 * p.padding - h.height)];
        }

        // The checks of headerEdge() for scene `name`'s panel `id`
        function edgeSteps(name: string, id: string): var {
            return [() => scene(name), () => {
                    const e = headerEdge(panel(id));
                    check(`header: ${name}: the body groupGap under the header, one line at its edge, no Divider above`, e, [e[1], e[1], 1, 0]);
                }];
        }

        // A shown test panel: `top` px of content, a ListBox of `rows`, a temporary Box, a ListBox of `tall`
        // two-line rows, a ListBox of `boxes` items of growing heights, `padding` round it (or an
        // EmptyState alone: `empty`)
        function mixed(top: int, rows: int, tall: int, empty: bool, padding: var, boxes: var): var {
            if (made)
                made.destroy();
            made = mixedPanel.createObject(screen, {
                width: Theme.panelWidth,
                active: true,
                lead: top,
                rows: count(rows),
                tallRows: count(tall),
                boxRows: count(boxes ?? 0),
                empty: empty,
                padding: padding ?? Theme.panelPadding
            });
            return hold(500);
        }

        steps: [
            // The visible panel is Theme.panelWidth (the lip the frame's
            // inset wider), 40 units: 552 px at 1.15
            () => scene("power/no-profiles"),
            () => {
                const p = panel("power");
                check("width: the panel is Theme.panelWidth", body.item.panelWidth - 2 * Theme.frameInset, Theme.panelWidth);
                check("width: the panel fills the frame", p.width, Theme.panelWidth);
                check("width: 552 px at 1.15", Theme.panelWidth, 552);
                // The minimum is power with its tiles alone: a row of tiles in the padding
                check("min: a row of tiles in the padding", Theme.panelMinHeight, 2 * Theme.panelPadding + Theme.tileHeight);
                check("min: power with its tiles alone is as tall", p.naturalHeight, Theme.panelMinHeight);
                check("min: the panel is at the minimum", p.implicitHeight, Theme.panelMinHeight);
                check("min: the frame follows it", body.item.frameHeight, p.implicitHeight);
            },
            // island.minHeight raises the minimum (before island.scale), the
            // content staying at the top
            () => scene("power/no-profiles", {
                    settings: {
                        island: {
                            minHeight: 200
                        }
                    }
                }),
            () => {
                const p = panel("power");
                check("minHeight: 200 is the minimum, times the scale", Theme.panelMinHeight, Theme.px(200));
                check("minHeight: the panel is at it", p.implicitHeight, Theme.panelMinHeight);
                check("minHeight: the frame follows it", body.item.frameHeight, p.implicitHeight);
            },
            () => scene("vpn/empty"),
            () => {
                const p = panel("vpn");
                check("clamp: vpn/empty is its natural height, clamped", p.implicitHeight, clamp(p));
                ok("clamp: vpn/empty between the minimum and the maximum", p.implicitHeight >= Theme.panelMinHeight && p.implicitHeight < Theme.panelMaxHeight, p.implicitHeight);
                check("clamp: vpn's title is the header", p.header !== null && p.header.mapToItem(p, 0, 0).y, p.padding);
            },
            // Every header ends on one line, the body groupGap under it
            ...t.edgeSteps("server/default", "server"),
            // A header over a body showing nothing: no line, no gap under it, the panel at least the minimum
            ...[["sound/apps-none", "sound"], ["server/no-services", "server"]].reduce((all, [name, id]) => all.concat([() => scene(name), () => {
                        const p = panel(id);
                        check(`bare header: ${name}: an empty body`, p.bodyScroll.contentHeight, 0);
                        check(`bare header: ${name}: no line, no gap, the panel the header in its padding`, t.bareHeader(p), [0, 0, 0]);
                        ok(`bare header: ${name}: at least the minimum`, p.implicitHeight >= Theme.panelMinHeight, [p.implicitHeight, Theme.panelMinHeight]);
                    }]), []),
            ...t.edgeSteps("vpn/connected", "vpn"),
            ...t.edgeSteps("vpn/several", "vpn"),
            ...t.edgeSteps("power/laptop", "power"),
            ...t.edgeSteps("notifications/default", "notifications"),
            ...t.edgeSteps("network/default", "network"),
            ...t.edgeSteps("sound/everything-mic", "sound"),
            ...t.edgeSteps("wallpaper/default", "look"),
            ...t.edgeSteps("clipboard/default", "clipboard"),
            ...t.edgeSteps("settings/groups", "settings"),
            ...t.edgeSteps("launcher/few", "launcher"),
            () => {
                const p = panel("launcher");
                check("header: a one-row header (the field), the body under it", [p.header.height, headerEdge(p)[0]], [Theme.rowHeight, p.padding + Theme.rowHeight + Theme.groupGap]);
                ok("header: the field on the row inset", Math.round(p.field.mapToItem(p.header, 0, 0).x) === Theme.rowPadding && Math.round(p.field.width) === Math.round(p.header.width - 2 * Theme.rowPadding), [p.field.mapToItem(p.header, 0, 0).x, p.field.width]);
            },
            // Every full panel exactly the maximum (no flatMap in QML's JS engine)
            ...[["launcher/scrolled", "launcher"], ["clipboard/many-scrolled", "clipboard"], ["settings/many-scrolled", "settings"], ["sound/apps-many-scrolled", "sound"], ["vpn/many", "vpn"], ["server/many", "server"], ["theme/default", "theme"], ["notifications/many", "notifications"], ["network/many-scrolled", "network"]].reduce((all, [name, id]) => all.concat([() => scene(name), () => {
                        const p = panel(id);
                        ok(`full: ${name}: exactly the maximum, its parts adding up to it`, full(p), [p.implicitHeight, p.naturalHeight, Theme.panelMaxHeight]);
                    }]), []),
            // Several servers: a list of Boxes, groupGap apart, each headed by a two-line row
            () => scene("server/many"),
            () => {
                const l = pieces(panel("server"), ListBox).find(x => x.visible) ?? null;
                const a = l?.itemAtIndex(l.count - 2), b = l?.itemAtIndex(l.count - 1);
                ok("servers: a list of Boxes", l !== null && l.kind === "boxes" && a instanceof Box, [l?.kind, a]);
                check("servers: groupGap apart", Math.round(b.y - a.y - a.height), Theme.groupGap);
                check("servers: a server heads its Box, its line under its name", [Math.round(b.head.mapToItem(b, 0, 0).y), b.head.height], [0, Theme.rowHeightTall]);
            },
            // The footer: one line on its top pixel row, groupGap under the body, its items groupGap under the line
            () => scene("notifications/default"),
            () => {
                const p = panel("notifications");
                const f = p.footer;
                const lines = pieces(f, Hairline).filter(l => l.visible && Math.round(l.mapToItem(f, 0, 0).y) === 0).length;
                const gap = f.mapToItem(p, 0, 0).y - (p.bodyScroll.mapToItem(p, 0, 0).y + p.bodyScroll.height);
                check("footer: one line at its top, groupGap under the body, its items groupGap under the line", [lines, Math.round(gap), Math.round(f.contentItem.y)], [1, Theme.groupGap, Theme.groupGap]);
            },
            // A long list takes what the field leaves, cut mid-row, inside the maximum
            () => scene("settings/many-scrolled"),
            () => {
                const p = panel("settings");
                const l = p.listBox;
                check("max: settings/many-scrolled is its natural height, clamped", p.implicitHeight, clamp(p));
                ok("max: exactly the maximum, its parts adding up to it", full(p), [p.implicitHeight, p.naturalHeight]);
                ok("max: the list scrolls itself", l.scrolls && !p.bodyScroll.scrolls, [l.scrolls, p.bodyScroll.scrolls]);
                check("max: the list takes all of its room", l.height, l.room);
                ok("max: the list ends inside the panel's padding", l.mapToItem(p, 0, 0).y + l.height <= p.implicitHeight - p.padding + 0.5, [l.mapToItem(p, 0, 0).y, l.height, p.implicitHeight]);
                ok("max: the field is the header's part", p.header !== null && p.header.parts[0] === p.field);
            },
            () => scene("launcher/scrolled"),
            () => {
                const p = panel("launcher");
                const l = p.listBox;
                check("rows: the list's room is the panel's level", l.room, p.listRoom);
                ok("rows: the list takes all of the room", l.scrolls && l.height === l.room, [l.scrolls, l.height, l.room]);
                ok("rows: the panel exactly the maximum", full(p), [p.implicitHeight, p.naturalHeight]);
                const bar = pieces(p, ScrollLane).find(b => b.parent === p) ?? null;
                const at = l.mapToItem(p, 0, 0);
                ok("lane: the bar shows", bar !== null && bar.visible, bar?.visible);
                check("lane: the bar is the panel's", bar?.parent === p, true);
                // A hidden panel keeps its header's room (its height is the
                // frame's target before it shows)
                const hidden = panel("clipboard");
                ok("hidden: a hidden panel keeps its header's room", !hidden.visible && hidden.headerRoom > 0, [hidden.visible, hidden.headerRoom]);
                ok("hidden: a hidden panel's list has its room", isFinite(hidden.listBox.room) && hidden.listBox.room > 0, hidden.listBox.room);
                check("lane: the bar in the lane", bar ? [Math.round(bar.x), Math.round(bar.y), bar.height] : null, [Math.round(at.x + l.width + Math.round((p.padding - Theme.scrollBarWidth) / 2)), Math.round(at.y), l.height]);
                p.select(0);
                return waitFor(() => l.itemAtIndex(0) !== null && inView(l, l.itemAtIndex(0)), 3000, "the first row in view");
            },
            () => {
                const p = panel("launcher");
                const l = p.listBox;
                ok("reveal: the first row in view", inView(l, l.itemAtIndex(0)));
                p.select(p.count - 1);
                return waitFor(() => l.itemAtIndex(p.count - 1) !== null && inView(l, l.itemAtIndex(p.count - 1)), 3000, "the last row in view");
            },
            () => {
                const p = panel("launcher");
                const l = p.listBox;
                ok("reveal: the last row in view", inView(l, l.itemAtIndex(p.count - 1)));
            },
            // The ghost: launcher/light then launcher/query replaces the selected row's object
            () => scene("launcher/empty"),
            () => scene("launcher/light"),
            () => scene("launcher/query"),
            () => {
                const l = panel("launcher").listBox;
                const rows = l.contentItem.children.filter(c => c.index !== undefined);
                check("ghost: one row per value", rows.length, l.values.length);
                check("ghost: no row of a removed value", rows.filter(c => c.index < 0).map(c => c.title), []);
                check("ghost: no current item", l.currentItem, null);
                check("ghost: one row at each place", new Set(rows.map(c => Math.round(c.y))).size, rows.length);
            },
            // A short list is as tall as its rows; its room is still the panel's level
            () => mixed(100, 3, 0, false),
            () => {
                const l = made.list;
                check("short: a short mixed body is its natural height", made.implicitHeight, clamp(made));
                ok("short: under the maximum", !made.atMax && !made.bodyScroll.scrolls, [made.atMax, made.bodyScroll.scrolls]);
                check("short: the list as tall as its rows", l.height, l.contentHeight);
                check("short: its room is the panel's level", l.room, made.listRoom);
                ok("short: the level is the rest of the body", made.listRoom > l.contentHeight + l.rowHeight && Math.abs(made.listRoom - freeOf(made)) < 0.5, [made.listRoom, l.contentHeight, freeOf(made)]);
            },
            // ... a long one takes all of the rest, the cut where it falls
            () => mixed(100, 30, 0, false),
            () => {
                const l = made.list;
                ok("long: the list scrolls itself, the body doesn't", l.scrolls && !made.bodyScroll.scrolls, [l.scrolls, made.bodyScroll.scrolls]);
                ok("long: exactly the maximum", full(made), [made.implicitHeight, made.naturalHeight]);
                check("long: the list all of the rest", l.height, freeOf(made));
            },
            // Two lists: the short one takes its rows, the long one all of the rest
            () => mixed(60, 3, 30, false),
            () => {
                const l = made.list, s = made.tall;
                check("share: the short list as tall as its rows", l.height, l.contentHeight);
                ok("share: the long one gets what the short one leaves", Math.abs(s.room - (freeOf(made) - l.contentHeight)) < 0.5, [s.room, freeOf(made), l.contentHeight]);
                check("share: the long one's room is the panel's level, the short one may grow to it", [s.room, l.room], [made.listRoom, made.listRoom]);
                ok("share: the long one takes all of its room", s.scrolls && s.height === s.room, [s.scrolls, s.height, s.room]);
                ok("share: the body doesn't scroll, the panel exactly the maximum", !made.bodyScroll.scrolls && full(made), [made.bodyScroll.contentHeight, made.implicitHeight, made.naturalHeight]);
                before = {
                    l: l.height,
                    s: s.height,
                    top: l.mapToItem(made, 0, 0).y,
                    room: made.listRoom
                };
                made.boxHeight = 3 * Theme.rowHeight;
                return hold(500);
            },
            // A temporary Box between them: no list's height changes, the body scrolls
            () => {
                const l = made.list, s = made.tall;
                ok("box: the box shows", made.box.visible);
                check("box: the lists keep their heights", [l.height, s.height], [before.l, before.s]);
                check("box: the list above stays put", l.mapToItem(made, 0, 0).y, before.top);
                ok("box: the panel at its maximum, the body scrolls", made.atMax && made.implicitHeight === Theme.panelMaxHeight && made.bodyScroll.scrolls, [made.atMax, made.implicitHeight, made.bodyScroll.scrolls]);
                // The short list takes rows that arrive while the box shows, up to its room
                made.rows = count(5);
                return hold(500);
            },
            () => {
                const l = made.list, s = made.tall;
                check("box: a short list grows to its rows", l.height, l.contentHeight);
                check("box: the rooms stay while the box shows", [made.listRoom, s.room, s.height], [before.room, before.room, before.s]);
                // Measured again while it shows: the box as nothing, its gap taken away too
                made.remeasureAll();
                return hold(500);
            },
            () => {
                before.open = made.listRoom;
                made.boxHeight = 0;
                return hold(500);
            },
            () => {
                const l = made.list, s = made.tall;
                check("box: rooms measured while it showed as at rest", made.listRoom, before.open);
                ok("box: closed, the level again", Math.abs(made.listRoom - (freeOf(made) - l.contentHeight)) < 0.5, [made.listRoom, freeOf(made), l.contentHeight]);
                ok("box: the long list in it", s.height === s.room && s.room === made.listRoom && s.height < before.s, [s.height, s.room, before.s]);
            },
            // A list with every row made keeps a row it revealed in view while its room changes
            () => mixed(60, 3, 30, false),
            () => {
                made.tall.allMade = true;
                return hold(300);
            },
            () => {
                const s = made.tall;
                s.revealItem(made.tallRow(29));
                return waitFor(() => inView(s, made.tallRow(29)), 3000, "tall row 29 in the list's view");
            },
            () => {
                before = {
                    s: made.tall.height
                };
                made.rows = count(6);
                return hold(500);
            },
            () => {
                const s = made.tall;
                ok("room: the long list's room smaller", s.height < before.s, [s.height, before.s]);
                ok("room: the row it revealed still in its view", inView(s, made.tallRow(29)), made.tallRow(29)?.mapToItem(s, 0, 0).y);
            },
            // Two long lists: the leftover shared in whole pixels, the last that scrolls the remainder, so the
            // panel is exactly the maximum
            () => mixed(60, 30, 30, false),
            () => {
                // An odd leftover
                before = {
                    top: freeOf(made) % 2 === 0 ? 61 : 60
                };
                return mixed(before.top, 30, 30, false);
            },
            () => {
                const l = made.list, s = made.tall, free = freeOf(made);
                ok("remainder: the leftover odd", Math.round(free) % 2 === 1, free);
                check("remainder: whole pixels each, the last list the remainder", [l.room, s.room], [Math.floor(free / 2), free - Math.floor(free / 2)]);
                check("remainder: each takes all of its room", [l.height, s.height], [l.room, s.room]);
                ok("remainder: the panel exactly the maximum", full(made), [made.implicitHeight, made.naturalHeight]);
            },
            // A list of Boxes: groupGap apart, the floor its first two items and half the third
            () => mixed(100, 0, 0, false, undefined, 8),
            () => {
                const b = made.boxes;
                const first = b.itemAtIndex(0), second = b.itemAtIndex(1);
                check("boxes: groupGap apart", Math.round(second.y - first.y - first.height), Theme.groupGap);
                ok("boxes: past its room all of it, the panel exactly the maximum", b.scrolls && b.height === b.room && full(made), [b.scrolls, b.height, b.room, made.implicitHeight]);
                // The last item in view, whole
                b.reveal(7, false);
                return waitFor(() => b.itemAtIndex(7) !== null && inView(b, b.itemAtIndex(7)), 3000, "the last box in view");
            },
            () => {
                const b = made.boxes;
                ok("boxes: a reveal shows the whole item", inView(b, b.itemAtIndex(7)), [b.contentY, b.itemAtIndex(7)?.y, b.itemAtIndex(7)?.height]);
                b.positionViewAtBeginning();
                return mixed(Theme.panelMaxHeight - 2 * Theme.panelPadding - 2 * Theme.rowHeight, 0, 0, false, undefined, 8);
            },
            () => {
                const b = made.boxes;
                check("boxes: the floor its first two items and half the third", b.height, made.boxHeightAt(0) + made.boxHeightAt(1) + made.boxHeightAt(2) / 2 + 2 * Theme.groupGap);
                ok("boxes: the body scrolls the rest", made.bodyScroll.scrolls && made.atMax, [made.bodyScroll.scrolls, made.atMax]);
                before = {
                    floor: b.height
                };
                b.positionViewAtEnd();
                return hold(300);
            },
            () => {
                const b = made.boxes;
                ok("boxes: scrolled to its end, its first items out of view", b.itemAtIndex(0) === null || !inView(b, b.itemAtIndex(0)), b.contentY);
                check("boxes: the floor stays", b.height, before.floor);
            },
            // A box under a short list: the panel grows by it, then the body scrolls
            () => mixed(100, 3, 0, false),
            () => {
                before = {
                    l: made.list.height,
                    panel: made.implicitHeight
                };
                made.boxHeight = 2 * Theme.rowHeight;
                return hold(500);
            },
            () => {
                ok("grow: the panel grows by the box", made.implicitHeight > before.panel + 2 * Theme.rowHeight && !made.atMax && !made.bodyScroll.scrolls, [made.implicitHeight, before.panel, made.atMax]);
                check("grow: the list keeps its height", made.list.height, before.l);
                made.boxHeight = Theme.panelMaxHeight;
                return hold(500);
            },
            () => {
                ok("grow: past the maximum the body scrolls", made.atMax && made.bodyScroll.scrolls, [made.atMax, made.bodyScroll.scrolls]);
                check("grow: the list keeps its height", made.list.height, before.l);
            },
            // Less than the lists' floors left: each at 2.5 of its rows, the body scrolls the rest
            () => mixed(Theme.panelMaxHeight - 2 * Theme.panelPadding - 2 * Theme.rowHeight, 30, 30, false),
            () => {
                const l = made.list, s = made.tall, b = made.bodyScroll;
                check("floor: the list at two rows and a half", l.height, floorOf(l));
                check("floor: the tall list at two tall rows and a half", s.height, floorOf(s));
                ok("floor: both lists scroll, the body too", l.scrolls && s.scrolls && b.scrolls && made.atMax, [l.scrolls, s.scrolls, b.scrolls, made.atMax]);
                // The lists' bars inside their right edges, the body's in the panel's lane
                const lb = laneOf(made, l), sb = laneOf(made, s), bb = laneOf(made, b.flick);
                ok("lanes: the three bars show", lb?.visible && sb?.visible && bb?.visible, [lb?.visible, sb?.visible, bb?.visible]);
                const lx = lb ? lb.mapToItem(l, 0, 0).x : -1, sx = sb ? sb.mapToItem(s, 0, 0).x : -1;
                ok("lanes: the list's bar inside its right edge", lx >= 0 && lx + lb.width <= l.width + 0.5, [lx, l.width]);
                ok("lanes: the tall list's bar inside its right edge", sx >= 0 && sx + sb.width <= s.width + 0.5, [sx, s.width]);
                ok("lanes: the body's bar right of the lists", bb && bb.mapToItem(made, 0, 0).x >= l.mapToItem(made, 0, 0).x + l.width - 0.5, bb?.mapToItem(made, 0, 0).x);
                // A row past the list's view: in its view, then the body's
                b.contentY = 0;
                l.reveal(29, false);
                return waitFor(() => l.itemAtIndex(29) !== null && inView(l, l.itemAtIndex(29)) && inView(b.flick, l.itemAtIndex(29)), 3000, "row 29 in the list's and the body's view");
            },
            () => {
                const l = made.list, b = made.bodyScroll;
                ok("nested: the row in the list's view", inView(l, l.itemAtIndex(29)), l.contentY);
                ok("nested: the row in the body's view", inView(b.flick, l.itemAtIndex(29)), b.contentY);
                // The same in a list of two-line rows
                b.contentY = 0;
                made.tall.reveal(29, false);
                return waitFor(() => made.tallRow(29) !== null && inView(made.tall, made.tallRow(29)) && inView(b.flick, made.tallRow(29)), 3000, "tall row 29 in the list's and the body's view");
            },
            () => {
                const s = made.tall, b = made.bodyScroll;
                ok("nested: a tall row in its list's view", inView(s, made.tallRow(29)), s.contentY);
                ok("nested: a tall row in the body's view", inView(b.flick, made.tallRow(29)), b.contentY);
                const l = made.list;
                b.contentY = 0;
                pointer.mouseWheel(l, l.width / 2, Theme.rowHeight / 2, 0, -120);
                return hold(400);
            },
            () => {
                ok("wheel: at a list's end the body scrolls", made.bodyScroll.contentY > 0, made.bodyScroll.contentY);
            },
            // ... and over a list too short to scroll
            () => mixed(Theme.panelMaxHeight - 2 * Theme.panelPadding - 2 * Theme.rowHeight, 2, 30, false),
            () => {
                const l = made.list;
                ok("wheel: a short list, the body scrolls", !l.scrolls && made.bodyScroll.scrolls, [l.scrolls, made.bodyScroll.scrolls]);
                pointer.mouseWheel(l, l.width / 2, Theme.rowHeight / 2, 0, -120);
                return hold(400);
            },
            () => {
                ok("wheel: over a short list the body scrolls", made.bodyScroll.contentY > 0, made.bodyScroll.contentY);
            },
            // Under a raised minimum an EmptyState fills the free room
            () => mixed(0, 0, 0, true, 0),
            () => {
                const e = made.emptyState;
                check("free: the panel at the minimum", made.implicitHeight, Theme.panelMinHeight);
                check("free: the EmptyState fills it", e.height, Theme.panelMinHeight);
                const lines = e.children[0];
                check("free: its lines in the middle", Math.round(lines.y + lines.height / 2), Math.round(e.height / 2));
                made.destroy();
                made = null;
            },
            // The key help
            () => scene("power/no-profiles"),
            () => {
                const p = panel("power");
                const rows = helpLine(p).split(",");
                check("help: power ends with the shared keys", rows.slice(-3).join(","), "Esc,Ctrl+Tab,F1 · ?");
                check("help: the view's own keys first", rows[0], p.keys[0].keys);
                check("help: Esc once", rows.filter(k => k === "Esc").length, 1);
                check("help: Esc closes", p.helpRows.find(r => r.keys === "Esc").text, "Close");
                p.forceActiveFocus();
                key(Qt.Key_F1);
                check("help: F1 shows it", p.helpShown, true);
                check("help: the body steps aside", p.bodyScroll.visible, false);
                // (the body alone is shorter)
                const tall = 2 * p.padding + p.headerRoom + (p.helpRows.length + 1) * Theme.headerHeight;
                return waitFor(() => p.naturalHeight >= tall && p.implicitHeight === Math.min(p.naturalHeight, Theme.panelMaxHeight), 3000, `the panel as tall as the help (${tall} at least)`);
            },
            () => {
                const p = panel("power");
                key(Qt.Key_Down);
                check("help: any key closes it", p.helpShown, false);
                check("help: the body is back", p.bodyScroll.visible, true);
                p.showHelp();
                check("help: showHelp() shows it", p.helpShown, true);
                p.hideHelp();
                check("help: hideHelp() closes it", p.helpShown, false);
                // The key that closes the help does nothing else
                key(Qt.Key_F1);
                key(Qt.Key_Right);
                check("help: power: the closing key moves no focus", [p.helpShown, p.tileItems().some(x => x.activeFocus)], [false, false]);
            },
            // F1 (and ? where nothing types) opens every panel's key help, its own keys first
            // (no flatMap in QML's JS engine)
            ...[["sound/default", "sound"], ["media/playing", "media"], ["vpn/connected", "vpn"], ["tray/default", "tray"], ["server/default", "server"]].reduce((all, [name, id]) => all.concat([
                    () => scene(name),
                    () => {
                        const p = panel(id);
                        check(`help: ${id}: closed on opening`, p.helpShown, false);
                        key(Qt.Key_F1);
                        check(`help: ${id}: F1 shows it`, p.helpShown, true);
                        const rows = helpLine(p).split(",");
                        check(`help: ${id}: its keys, then the shared ones`, rows, p.keys.map(k => k.keys).concat(["Esc", "Ctrl+Tab", "F1 · ?"]).filter((k, i, all) => all.indexOf(k) === i));
                        key(Qt.Key_F1);
                        check(`help: ${id}: F1 again closes it`, p.helpShown, false);
                        key(Qt.Key_Question, Qt.ShiftModifier);
                        check(`help: ${id}: ? shows it`, p.helpShown, true);
                    }
                ]), []),
            () => {
                key(Qt.Key_Escape);
                check("help: server: Esc closes the help, not the panel", [panel("server").helpShown, IslandState.mode], [false, "server"]);
                IslandState.open("tray", false);
                return hold(300);
            },
            () => {
                const p = panel("tray");
                key(Qt.Key_F1);
                check("help: tray: F1 before closing", [p.active, p.helpShown], [true, true]);
                before = {
                    tray: p
                };
                IslandState.close();
                return hold(300);
            },
            () => {
                check("help: tray: kept while the panel closes", [before.tray.active, before.tray.helpShown], [false, true]);
                IslandState.open("tray", false);
                return hold(300);
            },
            () => {
                const p = panel("tray");
                check("help: tray: the same view again", p === before.tray, true);
                check("help: tray: closed on opening again", [p.active, p.helpShown], [true, false]);
            },
            // A shared panel: its sections' keys, Tab and Shift+Tab
            () => {
                shared = sharedPanel.createObject(screen, {
                    width: Theme.panelWidth,
                    active: true
                });
                return hold(300);
            },
            () => {
                const s = shared;
                check("joined: the shown sections by order", s.shown.map(x => x.title).join(","), "One,Two");
                check("joined: the sections' keys under their titles", helpLine(s), "Tab · Shift+Tab,#One,1,#Two,2,Esc,Ctrl+Tab,F1");
                s.shown[1].keys = [];
                check("joined: one section with keys: no title", helpLine(s), "Tab · Shift+Tab,1,Esc,Ctrl+Tab,F1");
                s.shown[1].keys = [
                    {
                        keys: "Esc",
                        text: "Back"
                    }
                ];
                check("joined: a section's Esc in the shared one's place", helpLine(s), "Tab · Shift+Tab,#One,1,#Two,Esc,Ctrl+Tab,F1");
                check("joined: its text", s.helpRows.find(r => r.keys === "Esc").text, "Back");
                s.forceActiveFocus();
                check("tab: no stop focused at first", focusedStop(), "none");
                key(Qt.Key_Tab);
                check("tab: Tab to the first section", focusedStop(), "stop1");
                key(Qt.Key_Tab);
                check("tab: Tab to the next one", focusedStop(), "stop2");
                key(Qt.Key_Tab);
                check("tab: round to the first", focusedStop(), "stop1");
                key(Qt.Key_Backtab, Qt.ShiftModifier);
                check("tab: Shift+Tab back, round to the last", focusedStop(), "stop2");
                // From no stop (two stops: forward and back meet anywhere else)
                s.forceActiveFocus();
                key(Qt.Key_Backtab, Qt.ShiftModifier);
                check("tab: Shift+Tab from no stop: the last", focusedStop(), "stop2");
                key(Qt.Key_Tab, Qt.ControlModifier);
                check("tab: Ctrl+Tab is the island's", focusedStop(), "stop2");
                key(Qt.Key_Question, Qt.ShiftModifier);
                check("help: ? isn't the shared panel's", s.helpShown, false);
                key(Qt.Key_F1);
                check("help: F1 in a section shows it", s.helpShown, true);
                key(Qt.Key_Tab);
                ok("help: a key closes it, nothing else", !s.helpShown && focusedStop() === "stop2", [s.helpShown, focusedStop()]);
                s.shown[0].focusTarget = null;
                check("tab: one stop: no Tab line", helpLine(s), "#One,1,#Two,Esc,Ctrl+Tab,F1");
                s.destroy();
                shared = null;
            }
        ]
    }

    Component {
        id: sharedPanel

        SharedPanelView {
            PanelSection {
                order: 10
                title: "One"
                keys: [
                    {
                        keys: "1",
                        text: "The first"
                    }
                ]
                focusTarget: stop1

                Item {
                    id: stop1

                    objectName: "stop1"
                    implicitHeight: 40
                }
            }

            PanelSection {
                order: 20
                title: "Two"
                keys: [
                    {
                        keys: "2",
                        text: "The second"
                    }
                ]
                focusTarget: stop2

                Item {
                    id: stop2

                    objectName: "stop2"
                    implicitHeight: 40
                }
            }
        }
    }

    Component {
        id: mixedPanel

        PanelView {
            id: mp

            property int lead: 0
            property var rows: []
            property var tallRows: []
            property var boxRows: []
            property bool empty: false
            property real boxHeight: 0
            readonly property ListBox list: listBox
            readonly property ListBox tall: tallBox
            readonly property Box box: openBox
            readonly property EmptyState emptyState: emptyBox
            readonly property ListBox boxes: boxList

            function tallRow(i: int): Item {
                return tallBox.itemAtIndex(i);
            }

            // Item `i`'s height in the list of boxes: each a little taller than the one before
            function boxHeightAt(i: int): real {
                return 2 * Theme.rowHeight + 10 * i;
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: mp.lead
                visible: mp.lead > 0
                color: "transparent"
            }

            EmptyState {
                id: emptyBox

                visible: mp.empty
                text: "Nothing"
            }

            ListBox {
                id: listBox

                visible: mp.rows.length > 0
                values: mp.rows

                delegate: Rectangle {
                    width: ListView.view.width
                    height: Theme.rowHeight
                    color: "transparent"
                }
            }

            // Nothing in its place at rest, its gap too
            Box {
                id: openBox

                kind: "open"
                temporary: true
                visible: mp.boxHeight > 0

                Item {
                    Layout.fillWidth: true
                    implicitHeight: mp.boxHeight
                }
            }

            ListBox {
                id: tallBox

                lines: 2
                visible: mp.tallRows.length > 0
                values: mp.tallRows

                delegate: Rectangle {
                    width: ListView.view.width
                    height: Theme.rowHeightTall
                    color: "transparent"
                }
            }

            ListBox {
                id: boxList

                visible: mp.boxRows.length > 0
                kind: "boxes"
                values: mp.boxRows

                delegate: Rectangle {
                    required property int index

                    width: ListView.view.width
                    height: mp.boxHeightAt(index)
                    color: "transparent"
                }
            }
        }
    }

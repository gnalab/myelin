import qs.patterns

    // tests/frame: the panel frame (cut into the gallery shell by test.sh;
    // `root`, `body` and `screen` are the gallery's)
    GalleryRunner {
        id: t

        // The test's own panels (mixedPanel), made on the screen
        property var made: null
        // The test's shared panel (sharedPanel), made on the screen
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

        // A list's height is n whole rows and half of the next
        function halfRow(l: var): bool {
            const step = l.rowHeight + l.spacing;
            const n = (l.height - l.rowHeight / 2) / step;
            return Math.abs(n - Math.round(n)) < 0.01;
        }

        // The floor of a list: two rows and a half, by its own rows
        function floorOf(l: var): real {
            return 2 * (l.rowHeight + l.spacing) + l.rowHeight / 2;
        }

        // n values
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
            const lists = [p.list, p.tall].filter(l => l.visible);
            return p.bodyRoom - (p.bodyScroll.contentHeight - lists.reduce((a, l) => a + l.height, 0));
        }

        // A test panel of `top` px of content, then a ListBox of `rows`
        // rows, a temporary Box, a growable ScrollBox of `tall` tall rows,
        // `padding` round it (or an EmptyState alone: `empty`), shown; a
        // while for its measure
        function mixed(top: int, rows: int, tall: int, empty: bool, padding: var): var {
            if (made)
                made.destroy();
            made = mixedPanel.createObject(screen, {
                width: Theme.panelWidth,
                active: true,
                lead: top,
                rows: count(rows),
                tallRows: count(tall),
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
                // A short world: under the minimum, the panel is at it (power
                // with its tiles alone: 101 px at 1080)
                check("min: power with its tiles alone is 101 px", Theme.panelMinHeight, 101);
                ok("min: its content is shorter", p.naturalHeight < Theme.panelMinHeight, p.naturalHeight);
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
            // A long list world: the list takes what the field leaves, cut
            // through a row's middle, inside the panel's maximum
            () => scene("settings/many-scrolled"),
            () => {
                const p = panel("settings");
                const l = p.listBox;
                check("max: settings/many-scrolled is its natural height, clamped", p.implicitHeight, clamp(p));
                ok("max: within a row of the maximum", p.implicitHeight >= Theme.panelMaxHeight - (l.rowHeight + l.spacing) && p.implicitHeight <= Theme.panelMaxHeight, p.implicitHeight);
                ok("max: the list scrolls itself", l.scrolls && !p.bodyScroll.scrolls, [l.scrolls, p.bodyScroll.scrolls]);
                ok("max: the list is n rows and a half", halfRow(l), l.height);
                check("max: half of a row as tall as the list's", l.rowHeight, l.itemAtIndex(l.count - 1)?.height);
                ok("max: the list ends inside the panel's padding", l.mapToItem(p, 0, 0).y + l.height <= p.implicitHeight - p.padding + 0.5, [l.mapToItem(p, 0, 0).y, l.height, p.implicitHeight]);
                ok("max: the field is the header", p.header !== null && p.header === p.field);
            },
            () => scene("launcher/scrolled"),
            () => {
                const p = panel("launcher");
                const l = p.listBox;
                check("rows: the list's room is the panel's level", l.room, p.listRoom);
                ok("rows: the list takes the room, n rows and a half", l.scrolls && halfRow(l) && l.height === l.heightIn(p.listRoom), [l.scrolls, l.height, p.listRoom]);
                // The ScrollLane right of the list, in the panel
                const bar = pieces(p, ScrollLane).find(b => b.parent === p) ?? null;
                const at = l.mapToItem(p, 0, 0);
                ok("lane: the bar shows", bar !== null && bar.visible, bar?.visible);
                check("lane: the bar is the panel's", bar?.parent === p, true);
                // A hidden panel keeps its header's room (its height is the
                // frame's target before it shows)
                const hidden = panel("clipboard");
                ok("hidden: a hidden panel keeps its header's room", !hidden.visible && hidden.headerRoom > 0, [hidden.visible, hidden.headerRoom]);
                // ... and is measured while hidden: its list has its share
                ok("hidden: a hidden panel's list has its room", isFinite(hidden.listBox.room) && hidden.listBox.room > 0, hidden.listBox.room);
                check("lane: the bar in the lane", bar ? [Math.round(bar.x), Math.round(bar.y), bar.height] : null, [Math.round(at.x + l.width + Math.round((p.padding - Theme.scrollBarWidth) / 2)), Math.round(at.y), l.height]);
                // Reveal: the selected row stays in the list's view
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
            // The ghost: a query that replaces the selected row's object
            // (launcher/light then launcher/query, in the gallery's order)
            // leaves no row of the old list drawn over the new one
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
            // A short list: as tall as its rows; its room is the panel's
            // level all the same, the rest of the body (it grows by itself)
            () => mixed(100, 3, 0, false),
            () => {
                const l = made.list;
                check("short: a short mixed body is its natural height", made.implicitHeight, clamp(made));
                ok("short: under the maximum", !made.atMax && !made.bodyScroll.scrolls, [made.atMax, made.bodyScroll.scrolls]);
                check("short: the list as tall as its rows", l.height, l.contentHeight);
                check("short: its room is the panel's level", l.room, made.listRoom);
                ok("short: the level is the rest of the body", made.listRoom > l.contentHeight + l.rowHeight && Math.abs(made.listRoom - freeOf(made)) < 0.5, [made.listRoom, l.contentHeight, freeOf(made)]);
            },
            // ... a long one takes the rest, cut through a row's middle
            () => mixed(100, 30, 0, false),
            () => {
                const l = made.list;
                ok("long: the list scrolls itself, the body doesn't", l.scrolls && !made.bodyScroll.scrolls, [l.scrolls, made.bodyScroll.scrolls]);
                ok("long: inside the maximum, within a row of it", made.implicitHeight <= Theme.panelMaxHeight && made.implicitHeight > Theme.panelMaxHeight - (l.rowHeight + l.spacing), made.implicitHeight);
                ok("long: n rows and a half", halfRow(l), l.height);
            },
            // Two lists, one short: the short one takes its rows, the long
            // one what that leaves, cut through a tall row's middle
            () => mixed(60, 3, 30, false),
            () => {
                const l = made.list, s = made.tall;
                check("share: the short list as tall as its rows", l.height, l.contentHeight);
                ok("share: the long one gets what the short one leaves", Math.abs(made.listRoom - (freeOf(made) - l.contentHeight)) < 0.5, [made.listRoom, freeOf(made), l.contentHeight]);
                check("share: both lists' room is the level", [l.room, s.room], [made.listRoom, made.listRoom]);
                ok("share: the long one n tall rows and a half", s.scrolls && halfRow(s) && s.height === s.heightIn(made.listRoom), [s.scrolls, s.height, made.listRoom]);
                ok("share: the body doesn't scroll", !made.bodyScroll.scrolls, made.bodyScroll.contentHeight);
                before = {
                    l: l.height,
                    s: s.height,
                    top: l.mapToItem(made, 0, 0).y,
                    room: made.listRoom
                };
                made.boxHeight = 3 * Theme.rowHeight;
                return hold(500);
            },
            // A temporary Box opening between them: no list's height
            // changes; the panel grows to its maximum, the body scrolls
            () => {
                const l = made.list, s = made.tall;
                ok("box: the box shows", made.box.visible);
                check("box: the lists keep their heights", [l.height, s.height], [before.l, before.s]);
                check("box: the list above stays put", l.mapToItem(made, 0, 0).y, before.top);
                ok("box: the panel at its maximum, the body scrolls", made.atMax && made.implicitHeight === Theme.panelMaxHeight && made.bodyScroll.scrolls, [made.atMax, made.implicitHeight, made.bodyScroll.scrolls]);
                // The short list's rows grow while the box shows: it takes
                // them, up to its room; the other keeps its height
                made.rows = count(5);
                return hold(500);
            },
            () => {
                const l = made.list, s = made.tall;
                check("box: a short list grows to its rows", l.height, l.contentHeight);
                check("box: the rooms stay while the box shows", [made.listRoom, s.height], [before.room, before.s]);
                made.boxHeight = 0;
                return hold(500);
            },
            () => {
                const l = made.list, s = made.tall;
                ok("box: closed, the level again", Math.abs(made.listRoom - (freeOf(made) - l.contentHeight)) < 0.5, [made.listRoom, freeOf(made), l.contentHeight]);
                ok("box: the long list in it", s.height === s.heightIn(made.listRoom) && s.height < before.s, [s.height, before.s]);
            },
            // A box under a short list: the panel grows by it, the list
            // keeps its height; past the maximum the body scrolls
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
            // The other parts leave the lists less than their floors: each
            // at two rows and a half of its own rows, the panel at its
            // maximum, the body scrolls the rest
            () => mixed(Theme.panelMaxHeight - 2 * Theme.panelPadding - 2 * Theme.rowHeight, 30, 30, false),
            () => {
                const l = made.list, s = made.tall, b = made.bodyScroll;
                check("floor: the list at two rows and a half", l.height, floorOf(l));
                check("floor: the tall list at two tall rows and a half", s.height, floorOf(s));
                ok("floor: both lists scroll, the body too", l.scrolls && s.scrolls && b.scrolls && made.atMax, [l.scrolls, s.scrolls, b.scrolls, made.atMax]);
                // The lists' bars inside their right edges, the body's in
                // the panel's lane, right of them
                const lb = laneOf(made, l), sb = laneOf(made, s.flick), bb = laneOf(made, b.flick);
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
                // The same in a growable ScrollBox
                b.contentY = 0;
                made.tall.reveal(made.tallRow(29), false);
                return waitFor(() => inView(made.tall.flick, made.tallRow(29)) && inView(b.flick, made.tallRow(29)), 3000, "tall row 29 in the list's and the body's view");
            },
            () => {
                const s = made.tall, b = made.bodyScroll;
                ok("nested: a tall row in its list's view", inView(s.flick, made.tallRow(29)), s.contentY);
                ok("nested: a tall row in the body's view", inView(b.flick, made.tallRow(29)), b.contentY);
                const l = made.list;
                // The wheel over a list at its end scrolls the body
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
            // Under a raised minimum an EmptyState fills the free room, its
            // lines in the middle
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
            // Every panel has a key help: F1 (and ? where nothing types) on the panel as it opens,
            // its own keys first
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
            // A key that closes the help does only that where nothing types
            () => {
                key(Qt.Key_Escape);
                check("help: server: Esc closes the help, not the panel", [panel("server").helpShown, IslandState.mode], [false, "server"]);
                IslandState.open("tray", false);
                return hold(300);
            },
            // The help stays while the panel closes and is closed when it opens again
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
            property bool empty: false
            property real boxHeight: 0
            readonly property ListBox list: listBox
            readonly property ScrollBox tall: tallBox
            readonly property Box box: openBox
            readonly property EmptyState emptyState: emptyBox

            function tallRow(i: int): Item {
                return tallRepeater.itemAt(i);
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
                restRoom: -mp.spacing
                visible: mp.boxHeight > 0

                Item {
                    Layout.fillWidth: true
                    implicitHeight: mp.boxHeight
                }
            }

            ScrollBox {
                id: tallBox

                grows: true
                rowHeight: Theme.rowHeightTall
                spacing: Theme.rowGap
                visible: mp.tallRows.length > 0

                Repeater {
                    id: tallRepeater

                    model: mp.tallRows

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Theme.rowHeightTall
                        color: "transparent"
                    }
                }
            }
        }
    }

import qs.patterns

    // tests/frame: the panel frame (cut into the gallery shell by test.sh;
    // `root`, `body` and `screen` are the gallery's)
    Runner {
        id: t

        property bool shown: false
        // The test's own panels (mixedPanel), made on the screen
        property var made: null
        // The test's shared panel (sharedPanel), made on the screen
        property var shared: null

        prefix: "frame: "

        // A scenario of the gallery's file by name, `more` merged over it,
        // on screen; waitFor its end (the gallery's settle included)
        function scene(name: var, more: var): var {
            const s = Object.assign({}, root.scenarios.find(x => x.name === name) ?? {
                name: name
            }, more ?? {});
            shown = false;
            root.show(s, () => t.shown = true);
            return waitFor(() => t.shown, 20000, `the scene ${name}`);
        }

        function panel(id: string): var {
            return body.item.panels[id];
        }

        function clamp(p: var): real {
            return Math.max(Theme.panelMinHeight, Math.min(p.naturalHeight, Theme.panelMaxHeight));
        }

        // `item`'s top and bottom are inside `flick`'s view
        function inView(flick: var, item: var): bool {
            const y = item.mapToItem(flick, 0, 0).y;
            return y >= -0.5 && y + item.height <= flick.height + 0.5;
        }

        // A key pressed and released on the focused item
        function key(k: int, mods: int): void {
            pointer.keyClick(k, mods ?? Qt.NoModifier);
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

        // A test panel of `top` px of content, then a ListBox of `rows`
        // rows (at least `minRows`), `padding` round it (or an EmptyState
        // alone: `empty`), shown; a while for its measure
        function mixed(top: int, rows: int, minRows: int, empty: bool, padding: var): var {
            if (made)
                made.destroy();
            made = mixedPanel.createObject(screen, {
                width: Theme.panelWidth,
                active: true,
                lead: top,
                rows: Array.from({
                    length: rows
                }, (_, i) => i),
                minRows: minRows,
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
                const l = p.bodyList;
                check("max: settings/many-scrolled is its natural height, clamped", p.implicitHeight, clamp(p));
                ok("max: within a row of the maximum", p.implicitHeight >= Theme.panelMaxHeight - (l.rowHeight + l.spacing) && p.implicitHeight <= Theme.panelMaxHeight, p.implicitHeight);
                ok("max: the list scrolls itself", l.scrolls && !l.unfolded && !p.bodyScroll.scrolls, [l.scrolls, l.unfolded, p.bodyScroll.scrolls]);
                ok("max: the list is n rows and a half", halfRow(l), l.height);
                check("max: half of a row as tall as the list's", l.rowHeight, l.itemAtIndex(l.count - 1)?.height);
                ok("max: the list ends inside the panel's padding", l.mapToItem(p, 0, 0).y + l.height <= p.implicitHeight - p.padding + 0.5, [l.mapToItem(p, 0, 0).y, l.height, p.implicitHeight]);
                ok("max: the field is the header", p.header !== null && p.header === p.field);
            },
            () => scene("launcher/scrolled"),
            () => {
                const p = panel("launcher");
                const l = p.bodyList;
                // launcher.rows rows and a half
                check("rows: launcher.rows rows and a half", l.height, l.maxRows * (l.rowHeight + l.spacing) + l.rowHeight / 2);
                // The scroll bar in the lane right of the list, in the panel
                const bar = pieces(p, ScrollLane).find(b => b.parent === p) ?? null;
                const at = l.mapToItem(p, 0, 0);
                ok("lane: the bar shows", bar !== null && bar.visible, bar?.visible);
                check("lane: the bar is the panel's", bar?.parent === p, true);
                // A hidden panel keeps its header's room (its height is the
                // frame's target before it shows)
                const hidden = panel("clipboard");
                ok("hidden: a hidden panel keeps its header's room", !hidden.visible && hidden.headerRoom > 0, [hidden.visible, hidden.headerRoom]);
                // ... and is measured while hidden: its list has its share
                ok("hidden: a hidden panel's list has its share", isFinite(hidden.bodyList.panelRoom) && hidden.bodyList.panelRoom > 0, hidden.bodyList.panelRoom);
                check("lane: the bar in the lane", bar ? [Math.round(bar.x), Math.round(bar.y), bar.height] : null, [Math.round(at.x + l.width + Math.round((p.padding - Theme.scrollBarWidth) / 2)), Math.round(at.y), l.height]);
                // Reveal: the selected row stays in the list's view
                p.select(0);
                return waitFor(() => l.itemAtIndex(0) !== null && inView(l, l.itemAtIndex(0)), 3000, "the first row in view");
            },
            () => {
                const p = panel("launcher");
                const l = p.bodyList;
                ok("reveal: the first row in view", inView(l, l.itemAtIndex(0)));
                p.select(p.count - 1);
                return waitFor(() => l.itemAtIndex(p.count - 1) !== null && inView(l, l.itemAtIndex(p.count - 1)), 3000, "the last row in view");
            },
            () => {
                const p = panel("launcher");
                const l = p.bodyList;
                ok("reveal: the last row in view", inView(l, l.itemAtIndex(p.count - 1)));
            },
            // The ghost: a query that replaces the selected row's object
            // (launcher/light then launcher/query, in the gallery's order)
            // leaves no row of the old list drawn over the new one
            () => scene("launcher/empty"),
            () => scene("launcher/light"),
            () => scene("launcher/query"),
            () => {
                const l = panel("launcher").bodyList;
                const rows = l.contentItem.children.filter(c => c.index !== undefined);
                check("ghost: one row per value", rows.length, l.values.length);
                check("ghost: no row of a removed value", rows.filter(c => c.index < 0).map(c => c.title), []);
                check("ghost: no current item", l.currentItem, null);
                check("ghost: one row at each place", new Set(rows.map(c => Math.round(c.y))).size, rows.length);
            },
            // A mixed body under the maximum: the list keeps its fold
            () => mixed(100, 3, 0, false),
            () => {
                const l = made.list;
                check("unfold: a short mixed body is its natural height", made.implicitHeight, clamp(made));
                ok("unfold: not under the maximum", !l.unfolded && !made.unfolded && !made.atMax, [l.unfolded, made.unfolded, made.atMax]);
                check("unfold: the list as tall as its rows", l.height, l.contentHeight);
            },
            // ... and a long list in it: the list scrolls itself, the body
            // doesn't
            () => mixed(100, 30, 0, false),
            () => {
                const l = made.list;
                ok("fold: the list takes the rest, folded", !l.unfolded && l.scrolls && !made.bodyScroll.scrolls, [l.unfolded, l.scrolls, made.bodyScroll.scrolls]);
                ok("fold: inside the maximum", made.implicitHeight <= Theme.panelMaxHeight && made.implicitHeight > Theme.panelMaxHeight - (l.rowHeight + l.spacing), made.implicitHeight);
                ok("fold: n rows and a half", halfRow(l), l.height);
                // Scrolled to its end, then a long mixed body: the rest
                // leaves the list two rows, less than its minRows, so the
                // list unfolds and the body is the one scroll
                l.positionViewAtEnd();
                ok("fold: scrolled", l.contentY > l.originY, l.contentY);
                made.minRows = 3;
                made.lead = Theme.panelMaxHeight - 2 * Theme.panelPadding - 2 * Theme.rowHeight;
                return hold(500);
            },
            () => {
                const l = made.list;
                ok("unfold: past the maximum the list unfolds", l.unfolded && made.unfolded, [l.unfolded, made.unfolded]);
                check("unfold: as tall as its rows", l.height, l.contentHeight);
                check("unfold: no scroll of its own", l.interactive, false);
                check("unfold: the list shows from its top", l.contentY, l.originY);
                ok("unfold: the panel at its maximum", made.atMax && made.implicitHeight === Theme.panelMaxHeight, [made.atMax, made.implicitHeight]);
                ok("unfold: the body is the one scroll", made.bodyScroll.scrolls, made.bodyScroll.contentHeight);
                // Reveal maps into the body's scroll
                l.reveal(15, false);
                return waitFor(() => inView(made.bodyScroll.flick, l.itemAtIndex(15)), 3000, "row 15 in the body's view");
            },
            () => {
                const l = made.list;
                ok("reveal: unfolded, the row in the body's view", inView(made.bodyScroll.flick, l.itemAtIndex(15)), made.bodyScroll.contentY);
                check("reveal: the list itself didn't scroll", l.contentY, l.originY);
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
            // The key help, a page of every panel: power's keys, then the
            // shared ones; F1 shows it in place of the body, any key closes it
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
                // Once laid out, the panel is as tall as the help: its
                // label and a line per row at least (the body alone is
                // shorter)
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
            },
            // A shared panel joins its sections' keys, each group under its
            // section's title, a Tab line over them; Tab and Shift+Tab move
            // the keyboard between the sections' focus targets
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
            property int minRows: 0
            property bool empty: false
            readonly property ListBox list: listBox
            readonly property EmptyState emptyState: emptyBox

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
                minRows: mp.minRows

                delegate: Rectangle {
                    width: ListView.view.width
                    height: Theme.rowHeight
                    color: "transparent"
                }
            }
        }
    }

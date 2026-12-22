import qs.controls
import qs.patterns
import qs.widgets

    // tests/view-find: the launcher and the clipboard (cut into the gallery
    // shell by test.sh; `root`, `body`, `screen` and `pointer` are the
    // gallery's)
    GalleryRunner {
        id: t

        prefix: "find: "
        gallery: root
        body: body
        pointer: pointer

        // The pointer onto `item`'s middle, `dx` px on
        function moveOnto(item: var, dx: int): void {
            pointer.mouseMove(item, item.width / 2 + dx, item.height / 2);
        }

        // The clipboard's ItemRow of entry `i` (its delegate's row)
        function clipRow(p: var, i: int): var {
            const cell = p.listBox.itemAtIndex(i);
            return cell ? piece(cell, ItemRow) : null;
        }

        // The visible ones of `items`
        function shownOf(items: var): var {
            return items.filter(x => x.visible);
        }

        // The Label in `row` showing its title
        function titleOf(row: var): var {
            return pieces(row, Label).find(l => l.visible && l.text === row.title) ?? null;
        }

        function xIn(item: var, top: var): real {
            return Math.round(item.mapToItem(top, 0, 0).x);
        }

        function midY(item: var, top: var): real {
            return Math.round(item.mapToItem(top, 0, 0).y + item.height / 2);
        }

        steps: [
            // The launcher: a pointer moving onto an app with actions
            // selects it, its › with it
            () => scene("launcher/empty"),
            () => {
                const p = panel("launcher");
                const l = p.listBox;
                const i = l.values.findIndex((v, k) => k > 1 && v.actions.length > 0);
                ok("pointer: an app with actions past the second row", i > 1, i);
                check("pointer: the first row selected at first", p.selected, 0);
                t.target = i;
                // Its first position only counts as the start
                moveOnto(l.itemAtIndex(i), 0);
                return hold(300);
            },
            () => {
                const p = panel("launcher");
                const l = p.listBox;
                check("pointer: the pointer coming onto a row selects nothing", p.selected, 0);
                ok("pointer: the row under the resting pointer is hovered", l.itemAtIndex(t.target).hovered);
                moveOnto(l.itemAtIndex(t.target), 4);
                return waitFor(() => p.selected === t.target, 3000, "the launcher's row selected by a move");
            },
            () => {
                const p = panel("launcher");
                const l = p.listBox;
                check("pointer: a move selects the row", p.selected, t.target);
                ok("pointer: its › shows", l.itemAtIndex(t.target).showActions);
                ok("pointer: the first row's › went", l.itemAtIndex(0).hasActions && !l.itemAtIndex(0).showActions, [l.itemAtIndex(0).hasActions, l.itemAtIndex(0).showActions]);
            },
            // The clipboard: the same, its Pin and × with the selection
            () => scene("clipboard/default"),
            () => {
                const p = panel("clipboard");
                check("pointer: the clipboard's first entry selected at first", p.selected, 0);
                ok("pointer: the selected entry's buttons show without the pointer", clipRow(p, 0).showActions);
                moveOnto(clipRow(p, 3), 0);
                return hold(300);
            },
            () => {
                const p = panel("clipboard");
                check("pointer: coming onto an entry selects nothing", p.selected, 0);
                moveOnto(clipRow(p, 3), 4);
                return waitFor(() => p.selected === 3, 3000, "the clipboard's entry selected by a move");
            },
            () => {
                const p = panel("clipboard");
                check("pointer: a move selects the entry", p.selected, 3);
                check("pointer: the selection keeps the entry's key", p.selectedKey, p.results[3].key);
                ok("pointer: its Pin and × show", clipRow(p, 3).showActions);
                ok("pointer: the first entry's went", !clipRow(p, 0).showActions);
            },
            // A pointer pick neither opens the row nor scrolls the list (a row cut at the list's
            // lower edge stays cut); a key opens it
            () => scene("clipboard/many"),
            () => {
                const p = panel("clipboard");
                const l = p.listBox;
                let cut = -1;
                for (let i = 1; i < l.count && cut < 0; i++) {
                    const r = l.itemAtIndex(i);
                    const top = r ? r.y - l.contentY : Infinity;
                    if (r && top < l.height - 4 && top + r.height > l.height && p.results[i].kind !== "large")
                        cut = i;
                }
                ok("open: a row cut at the list's lower edge", cut > 0, cut);
                t.target = cut;
                t.startY = l.contentY;
                const r = l.itemAtIndex(cut);
                const visible = l.height - (r.y - l.contentY);
                pointer.mouseMove(r, r.width / 2, visible / 2);
                return hold(300);
            },
            () => {
                const p = panel("clipboard");
                const r = p.listBox.itemAtIndex(t.target);
                const visible = p.listBox.height - (r.y - p.listBox.contentY);
                pointer.mouseMove(r, r.width / 2 + 4, visible / 2);
                return waitFor(() => p.selected === t.target, 3000, "the cut row selected by the pointer");
            },
            () => hold(300),
            () => {
                const p = panel("clipboard");
                check("open: the pointer's pick doesn't open the row", clipRow(p, t.target).expanded, false);
                check("open: nor scroll the list", p.listBox.contentY, t.startY);
                ok("open: its Pin and × show", clipRow(p, t.target).showActions);
                p.field.forceActiveFocus();
                key(Qt.Key_Down);
                return hold(300);
            },
            () => {
                const p = panel("clipboard");
                check("open: Down selects the next row", p.selected, t.target + 1);
                ok("open: a key opens it", clipRow(p, t.target + 1).expanded || p.results[t.target + 1].kind === "large", p.results[t.target + 1].kind);
                ok("open: and scrolls to it", p.listBox.contentY > t.startY, [p.listBox.contentY, t.startY]);
                key(Qt.Key_Up);
                return hold(300);
            },
            () => {
                const p = panel("clipboard");
                ok("open: Up back: the row the pointer picked opens", clipRow(p, t.target).expanded);
            },
            // A click opens the row it picks
            () => scene("clipboard/default"),
            () => {
                const p = panel("clipboard");
                const r = clipRow(p, 3);
                pointer.mouseClick(r, r.width / 3, r.height / 2);
                check("open: a click selects and opens its row", [p.selected, p.pointed, clipRow(p, 3).expanded], [3, false, true]);
            },
            // No apps at all: "No apps found" and why
            () => scene("launcher/no-apps"),
            () => {
                const p = panel("launcher");
                const e = shownOf(pieces(p, EmptyState));
                check("empty: no apps: one EmptyState", e.length, 1);
                check("empty: no apps: its lines", e.length ? [e[0].text, e[0].reason] : null, ["No apps found", "Nothing in the applications folders"]);
                check("empty: no apps: no rows", p.listRows.length, 0);
            },
            () => scene("launcher/no-match"),
            () => {
                const e = shownOf(pieces(panel("launcher"), EmptyState));
                check("empty: no app matches", e.length ? [e[0].text, e[0].reason] : null, ["No apps match", ""]);
            },
            () => scene("clipboard/no-match"),
            () => {
                const e = shownOf(pieces(panel("clipboard"), EmptyState));
                check("empty: no entry matches", e.length ? [e[0].text, e[0].reason] : null, ["No entries match", ""]);
            },
            () => scene("clipboard/watch-off-empty"),
            () => {
                const e = shownOf(pieces(panel("clipboard"), EmptyState));
                check("empty: history off, and why", e.length ? [e[0].text, e[0].reason] : null, ["Clipboard history is off", "Copied text isn't kept"]);
            },
            // Esc, island.escape "clear" (the default): the text, then the
            // island
            () => scene("launcher/query"),
            () => {
                const p = panel("launcher");
                check("escape: launcher open", IslandState.mode, "launcher");
                p.field.forceActiveFocus();
                key(Qt.Key_Escape);
                check("escape: clear: Esc empties the field", p.field.text, "");
                check("escape: clear: the island stays", IslandState.mode, "launcher");
                key(Qt.Key_Escape);
                check("escape: clear: Esc on the empty field closes", IslandState.mode, "rest");
            },
            () => scene("launcher/query", {
                    settings: {
                        island: {
                            escape: "close"
                        }
                    }
                }),
            () => {
                const p = panel("launcher");
                p.field.forceActiveFocus();
                key(Qt.Key_Escape);
                check("escape: close: Esc closes at once", IslandState.mode, "rest");
                check("escape: close: the text kept", p.field.text, "fi");
            },
            () => scene("clipboard/search", {
                    settings: {
                        island: {
                            escape: "close"
                        }
                    }
                }),
            () => {
                const p = panel("clipboard");
                p.field.forceActiveFocus();
                key(Qt.Key_Escape);
                check("escape: close: the clipboard closes at once", IslandState.mode, "rest");
            },
            () => scene("clipboard/search"),
            () => {
                const p = panel("clipboard");
                p.field.forceActiveFocus();
                key(Qt.Key_Escape);
                check("escape: clear: the clipboard's field empties", [p.field.text, IslandState.mode], ["", "clipboard"]);
            },
            // launcher.hide leaves an app out by its desktop id, any case;
            // the setting changed alone lists it again
            () => scene("launcher/query", {
                    settings: {
                        launcher: {
                            hide: ["FireFox"]
                        }
                    }
                }),
            () => {
                const p = panel("launcher");
                check("hide: Firefox left out", p.apps.some(i => i.id === "firefox"), false);
                ok("hide: Files still listed", p.apps.some(i => i.name === "Files"), p.apps.map(i => i.id));
                Settings.load(JSON.stringify(root.baseSettings));
                root.appliedSettings = "";
                return waitFor(() => panel("launcher").apps.some(i => i.id === "firefox"), 3000, "hide: Firefox listed again once launcher.hide is empty");
            },
            // An app's actions: Esc goes back first (also under "close");
            // the back button; the rows without a lead
            () => scene("launcher/actions", {
                    settings: {
                        island: {
                            escape: "close"
                        }
                    }
                }),
            () => {
                const p = panel("launcher");
                ok("back: the actions show", p.actionsOf !== null);
                const rows = p.listBox.values.map((v, i) => p.listBox.itemAtIndex(i)).filter(r => r !== null);
                ok("back: action rows", rows.length > 1, rows.length);
                check("back: an action row has no lead: its title at the row's inset", rows.map(r => xIn(titleOf(r), r)), rows.map(() => Theme.rowPadding));
                const b = shownOf(pieces(p.field, IconButton));
                check("back: one back button in the field", b.map(x => x.name), ["Back to Firefox"]);
                p.field.forceActiveFocus();
                key(Qt.Key_Escape);
                check("escape: in the actions Esc goes back first", [p.actionsOf, IslandState.mode, p.field.text], [null, "launcher", "firefox"]);
                p.openActions(p.rows[0]);
                return waitFor(() => shownOf(pieces(p.field, IconButton)).length === 1, 3000, "the back button");
            },
            () => {
                const p = panel("launcher");
                shownOf(pieces(p.field, IconButton))[0].clicked();
                check("back: the back button goes back", p.actionsOf, null);
            },
            // The launcher's calculation over its apps: a Divider between
            () => scene("launcher/calc-auto-apps"),
            () => {
                const p = panel("launcher");
                const d = shownOf(pieces(p.bodyScroll, Divider));
                const s = shownOf(pieces(p.bodyScroll, Section));
                check("divider: one between the calculation and Apps", d.length, 1);
                ok("divider: under the calculation, over Apps", d.length === 1 && s.length === 1 && d[0].mapToItem(p, 0, 0).y < s[0].mapToItem(p, 0, 0).y, [d.length, s.length]);
            },
            // The clipboard's Pinned and History: a Divider between, over
            // the first history entry's label
            () => scene("clipboard/default"),
            () => {
                const p = panel("clipboard");
                const firstHistory = p.results.findIndex(e => e.db === "history");
                ok("divider: pinned entries above the history", firstHistory > 0, firstHistory);
                const d = shownOf(pieces(p.listBox, Divider));
                check("divider: one in the list", d.length, 1);
                const cell = p.listBox.itemAtIndex(firstHistory);
                const label = cell ? shownOf(pieces(cell, Section))[0] : null;
                ok("divider: over History", d.length === 1 && label?.title === "History" && d[0].mapToItem(p, 0, 0).y < label.mapToItem(p, 0, 0).y, [label?.title]);
                // Every entry led in the lead column: the titles at one edge
                const xs = p.results.map((e, i) => clipRow(p, i)).filter(r => r !== null && r.visible).map(r => xIn(titleOf(r), r));
                ok("lead: rows to compare", xs.length >= 4, xs.length);
                check("lead: every entry's text at one edge", new Set(xs).size, 1);
                check("lead: at the text column", xs[0], Theme.rowPadding + Theme.rowIconSize + Theme.rowPadding);
                // ... each with something drawn there: a plain text the
                // text glyph
                const led = p.results.map((e, i) => clipRow(p, i)).filter(r => r !== null && r.visible).map(r => [Icon, Swatch, Picture].some(k => shownOf(pieces(r, k)).some(x => xIn(x, r) < Theme.rowPadding + Theme.rowIconSize)));
                check("lead: every entry has a lead drawn", led.filter(x => !x).length, 0);
                const text = p.results.findIndex(e => e.kind === "text");
                const glyph = text >= 0 ? shownOf(pieces(clipRow(p, text), Icon)).find(x => xIn(x, clipRow(p, text)) < Theme.rowPadding + Theme.rowIconSize) : null;
                check("lead: plain text has the text glyph", glyph?.name, "text");
            },
            () => scene("clipboard/search"),
            () => {
                check("divider: none while searching", shownOf(pieces(panel("clipboard").listBox, Divider)).length, 0);
            },
            () => scene("clipboard/history-only"),
            () => {
                check("divider: none without pinned entries", shownOf(pieces(panel("clipboard").listBox, Divider)).length, 0);
            },
            // The open image keeps its first line
            () => scene("clipboard/selected-image"),
            () => {
                const p = panel("clipboard");
                const r = clipRow(p, 1);
                const entry = p.results[1];
                check("open: the image selected", p.selected, 1);
                ok("open: the row opens", r.expanded);
                check("open: its text is the first line's title", [r.title, r.subtitle], [entry.text, ""]);
                const pics = shownOf(pieces(r, Picture));
                const thumb = pics.find(x => x.size === "small") ?? null;
                const preview = pics.find(x => x.size === "large") ?? null;
                ok("open: the thumbnail stays in the lead", thumb !== null);
                ok("open: the preview shows", preview !== null);
                const title = titleOf(r);
                if (thumb && preview && title) {
                    check("open: the thumbnail on the title's line", midY(thumb, r), midY(title, r));
                    ok("open: the preview under the first line", preview.mapToItem(r, 0, 0).y >= title.mapToItem(r, 0, 0).y + title.height, [preview.mapToItem(r, 0, 0).y, title.mapToItem(r, 0, 0).y + title.height]);
                    check("open: the preview from the text's edge", xIn(preview, r), xIn(title, r));
                    check("open: the preview's corners are the large picture's", preview.radius, Theme.rowRadius);
                    check("open: the thumbnail's are the small one's", thumb.radius, Theme.smallRadius);
                    const remove = shownOf(pieces(r, IconButton)).find(b => b.name === "Remove") ?? null;
                    ok("open: its buttons show", r.showActions && remove !== null);
                    if (remove)
                        check("open: the buttons on the first line", midY(remove, r), midY(title, r));
                }
            },
            () => scene("clipboard/open-image-confirm-clear"),
            () => {
                const p = panel("clipboard");
                const trash = shownOf(pieces(p.field, IconButton)).find(b => b.name === "Clear history") ?? null;
                ok("open: the trash armed", trash?.armed === true, trash?.armed);
                const r = clipRow(p, 1);
                ok("open: the image still open, its first line kept", r.expanded && r.title === p.results[1].text, [r.expanded, r.title]);
            },
            // A wheel scroll under a still pointer moves the selection to the row now under it
            () => scene("launcher/empty"),
            () => {
                const l = panel("launcher").listBox;
                moveOnto(l.itemAtIndex(2), 0);
                return hold(100);
            },
            () => {
                const l = panel("launcher").listBox;
                const r = l.itemAtIndex(2);
                moveOnto(r, 4);
                t.wheelAt = r.mapToItem(null, r.width / 2 + 4, r.height / 2);
                return hold(200);
            },
            () => {
                const p = panel("launcher");
                check("wheel: the pointer's row selected first", p.selected, 2);
                const r = p.listBox.itemAtIndex(2);
                pointer.mouseWheel(r, r.width / 2 + 4, r.height / 2, 0, -120);
                return hold(600);
            },
            () => {
                const p = panel("launcher");
                const l = p.listBox;
                ok("wheel: the list scrolled", l.contentY > 0, l.contentY);
                const at = l.mapFromItem(null, t.wheelAt.x, t.wheelAt.y);
                const under = l.indexAt(at.x + l.contentX, at.y + l.contentY);
                ok("wheel: another row under the pointer", under > 2, under);
                check("wheel: the selection on the row under the pointer", p.selected, under);
                const lit = [];
                for (let i = 0; i < l.count; i++) {
                    const r = l.itemAtIndex(i);
                    if (r && (r.selected || r.hoverShown))
                        lit.push(i);
                }
                check("wheel: one row lit", lit, [under]);
                t.wheelUnder = under;
                moveOnto(l.itemAtIndex(under), 8);
                return hold(200);
            },
            // A pointer move after the scroll picks by the scrolled position once, not twice
            () => {
                const p = panel("launcher");
                ok("wheel: the list still scrolled", p.listBox.contentY > 0, p.listBox.contentY);
                check("wheel: a move after the scroll keeps the row under the pointer", p.selected, t.wheelUnder);
                key(Qt.Key_Down);
                return hold(200);
            },
            () => {
                const p = panel("launcher");
                const l = p.listBox;
                const lit = [];
                for (let i = 0; i < l.count; i++) {
                    const r = l.itemAtIndex(i);
                    if (r && (r.selected || r.hoverShown))
                        lit.push(i);
                }
                check("one highlight: Down under a resting pointer lights only the selection", lit, [p.selected - p.topCount]);
            },
            // "=" and "$" on an empty query switch the mode; the symbol never shows in the field
            () => scene("launcher/empty"),
            () => {
                const f = piece(panel("launcher"), Field);
                t.texts = [];
                f.textChanged.connect(() => t.texts = t.texts.concat([f.text]));
                key(Qt.Key_Equal);
                return hold(300);
            },
            () => {
                const p = panel("launcher");
                check("prefix: = opens the calculator", p.current, "calc");
                check("prefix: the = never in the field", t.texts.filter(x => x.startsWith("=")).length, 0);
                p.back();
                t.texts = [];
                return hold(200);
            },
            () => {
                key(Qt.Key_Dollar, Qt.ShiftModifier);
                return hold(300);
            },
            () => {
                const p = panel("launcher");
                check("prefix: $ opens run", p.current, "run");
                check("prefix: the $ never in the field", t.texts.filter(x => x.startsWith("$")).length, 0);
            }
        ]

        property var texts: []
        property point wheelAt
        property int wheelUnder: -1

        property int target: -1
        property real startY: 0
    }

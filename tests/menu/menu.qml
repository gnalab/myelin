    // tests/menu: the island's menu (cut into the real shell.qml by
    // test.sh). Anchors are test items on the island's surface, placed in
    // its window's coordinates; keys and clicks are QtQuick.Test's, sent to
    // the island's window.
    Runner {
        id: t

        // onPick's calls, the anchor, the TestCase in the island's window
        property var picks: []
        property Item anchor: null
        property var tc: null
        // A second MenuLayer (the layer of an island about to be rebuilt)
        property var extra: null
        // The menu's height, for the next anchor
        property real tall: 0
        // The five-entry menu's width, away from the surface's sides
        property real wide: 0

        prefix: "menu: "

        property var grabs: []
        // The menus alone, in the window's coordinates: the window's
        // overlay (T.Menu popups) or else the MenuLayer, through a
        // ShaderEffectSource (the root item and the overlay have no QML
        // engine to grab with)
        function grab(n: string): void {
            const w = IslandState.body.Window.window;
            const ov = Array.from(w.contentItem.children).find(c => String(c).startsWith("QQuickOverlay")) ?? null;
            const usesOverlay = ov !== null && Array.from(ov.children).some(c => c.visible);
            const src = usesOverlay ? ov : IslandState.body.menuLayer;
            const p = src.mapToItem(null, 0, 0);
            const ess = Qt.createQmlObject("import QtQuick; ShaderEffectSource { live: true }", IslandState.body);
            ess.sourceItem = src;
            ess.sourceRect = Qt.rect(-p.x, -p.y, w.width, w.height);
            ess.width = w.width;
            ess.height = w.height;
            ess.opacity = 0.001;
            Qt.callLater(() => ess.grabToImage(r => {
                ess.destroy();
                r.saveToFile("/tmp/claude-0/s/849632722059/scratchpad/menuspike/grab-spike/" + n + ".png");
                t.grabs = t.grabs.concat([n]);
            }));
        }

        function layer(): var {
            return IslandState.body.menuLayer;
        }

        function menu(): var {
            return layer().menu;
        }

        // An item's rect in the island's window
        function win(item: var): rect {
            // (a menu is a popup: its background is its rect)
            if (item.mapToItem === undefined)
                item = item.background;
            const p = item.mapToItem(null, 0, 0);
            return Qt.rect(Math.round(p.x), Math.round(p.y), Math.round(item.width), Math.round(item.height));
        }

        // `inner` lies inside `outer` (rects, 1 px slack)
        function inside(outer: rect, inner: rect): bool {
            return inner.x >= outer.x - 1 && inner.y >= outer.y - 1 && inner.x + inner.width <= outer.x + outer.width + 1 && inner.y + inner.height <= outer.y + outer.height + 1;
        }

        // A w x h anchor at (x, y) of the island's window, with the keyboard
        function anchorAt(x: real, y: real, w: real, h: real): var {
            if (anchor !== null)
                anchor.destroy();
            const b = IslandState.body;
            const p = b.mapFromItem(null, x, y);
            anchor = anchorItem.createObject(b, {
                x: p.x,
                y: p.y,
                width: w,
                height: h
            });
            return anchor;
        }

        // `n` plain entries; with `sub`, the second one (or the `subAt`th)
        // opens a submenu of three
        function entries(n: int, sub: bool, subAt: var): var {
            return Array.from({
                length: n
            }, (_, i) => sub && i === (subAt ?? 1) ? {
                    text: "More",
                    hasChildren: true,
                    children: [
                        {
                            text: "Sub 0"
                        },
                        {
                            text: "Sub 1"
                        },
                        {
                            text: "Sub 2"
                        }
                    ]
                } : {
                    text: `Entry ${i}`
                });
        }

        // A menu of `n` entries at the anchor, once the anchor has the
        // keyboard; waits until it shows. The island's window gets the
        // keyboard first (a compositor gives the layer surface its Exclusive
        // focus; offscreen a click catcher's window took it when it showed)
        function open(n: int, sub: bool, subAt: var): var {
            const w = IslandState.body.Window.window;
            w.requestActivate();
            picks = [];
            let asked = false;
            return waitFor(() => {
                if (!asked) {
                    if (!w.active)
                        return false;
                    t.anchor.forceActiveFocus();
                    IslandState.openMenu({
                        anchorItem: t.anchor,
                        entries: t.entries(n, sub, subAt),
                        onPick: e => t.picks = t.picks.concat([e.text])
                    });
                    asked = true;
                }
                return t.menu().shown && t.menu().height > 0;
            }, 3000, "the menu");
        }

        function key(k: int, mods: int): void {
            tc.keyClick(k, mods ?? Qt.NoModifier);
        }

        steps: [
            () => waitFor(() => IslandState.body !== null && Theme.outputWidth > 0 && IslandState.body.width > 0, 10000, "the island"),
            () => {
                tc = testCase.createObject(IslandState.body);
                // The island's window spans the output (the layer surface's
                // anchors, which the offscreen copy drops) and the pointer is
                // off the island (offscreen it starts on it)
                const w = IslandState.body.Window.window;
                w.width = Theme.outputWidth;
                ok("setup: the window spans the surface", w.width === Theme.outputWidth && w.height === Theme.surfaceHeight, [w.width, w.height, Theme.outputWidth, Theme.surfaceHeight]);
                const p = IslandState.body.mapFromItem(null, 2, w.height - 2);
                tc.mouseMove(IslandState.body, p.x, p.y);
                // A pinned panel to open menus over
                IslandState.open("power", false);
                return waitFor(() => IslandState.mode === "power", 3000, "power open");
            },
            // Without a menu the pinned panel closes on its own after
            // island.closeDelay (the pointer is off the island)
            () => waitFor(() => IslandState.mode === "rest", 3000, "the panel's own close"),
            () => {
                ok("hold: without a menu the panel closes on its own", IslandState.mode === "rest");
                IslandState.open("power", false);
                return waitFor(() => IslandState.mode === "power", 3000, "power open");
            },
            // Under the anchor, its start on the anchor's start
            () => {
                anchorAt(200, 120, 80, 22);
                return open(5, true);
            },
            () => {
                const m = menu();
                const r = win(m);
                const a = win(anchor);
                check("place: the menu's start on the anchor's start", r.x, a.x);
                t.wide = r.width;
                ok("place: under the anchor", Math.abs(r.y - (a.y + a.height + Theme.gapSmall)) <= 1, [r.y, a.y + a.height + Theme.gapSmall]);
                ok("place: as tall as its rows", r.height < Theme.panelMaxHeight, r.height);
                ok("input: menuShown", IslandState.menuShown);
                ok("input: the mask's rect holds the menu", inside(IslandState.menuRect, r), [IslandState.menuRect, r]);
                ok("input: the menu has the keyboard", m.activeFocus);
                // Held: past the close delay the panel stays
                return hold(1200);
            },
            () => {
                t.grab("open");
                return waitFor(() => t.grabs.includes("open"), 3000, "grab open");
            },
            () => {
                check("hold: the menu holds the pinned panel", IslandState.mode, "power");
                // Keys the menu doesn't take stay with it: Ctrl+Tab doesn't
                // switch the panel under it
                key(Qt.Key_Tab, Qt.ControlModifier);
                check("input: Ctrl+Tab doesn't reach the island", IslandState.mode, "power");
                ok("input: ... and the menu stays", menu().shown);
                // Down to "More", Right: its submenu beside it
                // (Qt: Tab, Ctrl+Tab too, moves the focus through the
                // popup's rows: the first row is current now)
                check("keys: Ctrl+Tab made the first row current (Qt's popup tab chain)", menu().currentIndex, 0);
                key(Qt.Key_Down);
                key(Qt.Key_Right);
                return waitFor(() => menu().submenu !== null && menu().submenu.shown && menu().submenu.width > 0, 3000, "the submenu");
            },
            () => {
                t.grab("sub");
                return waitFor(() => t.grabs.includes("sub"), 3000, "grab sub");
            },
            () => {
                const m = menu();
                const r = win(m);
                const s = win(m.submenu);
                ok("place: the submenu on the right", s.x >= r.x + r.width, [r, s]);
                ok("input: the mask's rect holds the submenu", inside(IslandState.menuRect, s), [IslandState.menuRect, s]);
                // Esc: the submenu goes, the menu stays
                key(Qt.Key_Escape);
                ok("keys: Esc closes the submenu", m.submenu === null || !m.submenu.shown);
                ok("keys: ... not the menu", m.shown);
                key(Qt.Key_Escape);
                ok("keys: Esc again closes the menu", !m.shown);
                check("keys: ... not the island", IslandState.mode, "power");
                ok("keys: menuShown off, no spec", !IslandState.menuShown && IslandState.menuSpec === null, [IslandState.menuShown, IslandState.menuSpec]);
                check("input: the mask's rect is empty again", IslandState.menuRect.width, 0);
                ok("input: the keyboard back with the anchor", t.anchor.activeFocus);
                // The panel closes on its own again
                return waitFor(() => IslandState.mode === "rest", 3000, "the panel's own close");
            },
            () => {
                ok("hold: closed, the panel closes on its own", IslandState.mode === "rest");
                IslandState.open("power", false);
                return waitFor(() => IslandState.mode === "power", 3000, "power open");
            },
            // A pick calls onPick once and closes the menu
            () => {
                anchorAt(200, 120, 80, 22);
                return open(5, true);
            },
            () => {
                key(Qt.Key_Down);
                key(Qt.Key_Return);
                check("keys: Enter picks, onPick once", picks, ["Entry 0"]);
                ok("keys: the pick closes the menu", !menu().shown && IslandState.menuSpec === null);
                return open(5, true);
            },
            () => {
                key(Qt.Key_Down);
                key(Qt.Key_Down);
                key(Qt.Key_Right);
                return waitFor(() => menu().submenu !== null && menu().submenu.shown, 3000, "the submenu");
            },
            () => {
                key(Qt.Key_Down);
                key(Qt.Key_Return);
                check("keys: a pick in the submenu, onPick once", picks, ["Sub 1"]);
                ok("keys: ... and the whole menu closes", !menu().shown && IslandState.menuSpec === null);
                return open(5, false);
            },
            // A click on the island off the menu closes only the menu: the
            // item under it gets no press
            () => {
                const b = IslandState.body;
                const under = clickTarget.createObject(b, {
                    x: b.width / 2 - 10,
                    y: 0,
                    width: 20,
                    height: 8
                });
                tc.mouseClick(b, b.width / 2, 4);
                const presses = under.presses;
                under.destroy();
                ok("input: a click off the menu closes it", !menu().shown && IslandState.menuSpec === null);
                check("input: ... not the island", IslandState.mode, "power");
                check("input: ... and reaches nothing under it", presses, 0);
                return open(5, false);
            },
            // A change of state closes it
            () => {
                IslandState.open("bar", false);
                ok("input: a change of state closes the menu", !menu().shown && IslandState.menuSpec === null && !IslandState.menuShown);
                IslandState.open("power", false);
                return waitFor(() => IslandState.mode === "power", 3000, "power open");
            },
            // Near the surface's bottom: above the anchor
            () => {
                anchorAt(200, Theme.surfaceHeight - 30, 80, 22);
                return open(5, false);
            },
            () => {
                const r = win(menu());
                const a = win(anchor);
                ok("place: near the bottom it turns up", r.y + r.height <= a.y, [r, a]);
                ok("place: ... on the surface", r.y >= 0, r.y);
                check("place: ... its start on the anchor's start", r.x, a.x);
                IslandState.closeMenu();
                // Many entries: the panel's maximum, then they scroll
                anchorAt(200, 120, 80, 22);
                return open(80, false);
            },
            // (its rows laid out)
            () => waitFor(() => Math.round(t.menu().height) >= Theme.panelMaxHeight, 3000, "the long menu's height"),
            () => {
                t.grab("long");
                return waitFor(() => t.grabs.includes("long"), 3000, "grab long");
            },
            () => {
                const m = menu();
                check("place: at most the panel's maximum", Math.round(m.height), Theme.panelMaxHeight);
                const list = m.contentItem;
                ok("place: its rows scroll", list.contentHeight > list.height, [list.contentHeight, list.height]);
                ok("input: the mask's rect holds it", inside(IslandState.menuRect, win(m)), [IslandState.menuRect, win(m)]);
                IslandState.closeMenu();
                // At the surface's right edge: the menu stays on it, its
                // submenu turns left
                anchorAt(Theme.outputWidth - 60, 120, 50, 22);
                return open(5, true);
            },
            () => {
                const r = win(menu());
                ok("place: never past the surface's right side", r.x + r.width <= Theme.outputWidth + 1, [r, Theme.outputWidth]);
                check("place: ... moved, not cut to fit", r.width, t.wide);
                key(Qt.Key_Down);
                key(Qt.Key_Down);
                key(Qt.Key_Right);
                return waitFor(() => menu().submenu !== null && menu().submenu.shown && menu().submenu.width > 0, 3000, "the submenu");
            },
            () => {
                t.grab("left");
                return waitFor(() => t.grabs.includes("left"), 3000, "grab left");
            },
            () => {
                const m = menu();
                const r = win(m);
                const s = win(m.submenu);
                ok("place: at the right edge the submenu turns left", s.x + s.width <= r.x, [r, s]);
                ok("place: ... on the surface", s.x >= 0, s.x);
                ok("input: the mask's rect holds both", inside(IslandState.menuRect, r) && inside(IslandState.menuRect, s), [IslandState.menuRect, r, s]);
                IslandState.closeMenu();
                ok("input: closeMenu closes it", !m.shown);
                // A submenu from the last row of a menu that ends at the
                // surface's bottom: moved up to stay on the surface
                anchorAt(200, 120, 80, 22);
                return open(6, true, 5);
            },
            // Its six rows laid out (the height read at once is the old one)
            () => waitFor(() => menu().height === 6 * Theme.menuRowHeight + 2 * Theme.menuPadding, 3000, "the menu's six rows"),
            () => {
                t.tall = menu().height;
                IslandState.closeMenu();
                anchorAt(200, Theme.surfaceHeight - t.tall - Theme.gapSmall - 22 - 2, 80, 22);
                return open(6, true, 5);
            },
            () => {
                const r = win(menu());
                ok("place: the low menu opens under its anchor", r.y > win(anchor).y, [r, win(anchor)]);
                menu().currentIndex = 5;
                key(Qt.Key_Right);
                return waitFor(() => menu().submenu !== null && menu().submenu.shown && menu().submenu.height > 0, 3000, "the low submenu");
            },
            () => {
                t.grab("low");
                return waitFor(() => t.grabs.includes("low"), 3000, "grab low");
            },
            () => {
                const m = menu();
                const s = win(m.submenu);
                ok("place: a low submenu stays on the surface", s.y + s.height <= Theme.surfaceHeight + 1, [s, Theme.surfaceHeight]);
                ok("place: ... moved up to end at the surface's bottom", Math.abs(s.y + s.height - Theme.surfaceHeight) <= 1, [s, Theme.surfaceHeight]);
                check("place: ... whole, not cut to fit", s.height, 3 * Theme.menuRowHeight + 2 * Theme.menuPadding);
                ok("input: the mask's rect holds it", inside(IslandState.menuRect, s), [IslandState.menuRect, s]);
                IslandState.closeMenu();
                // An island rebuilt (a new output) with the menu open: the
                // old island's MenuLayer goes, and the menu closes with it
                // (in a window of its own, as a rebuilt island's is: a
                // T.Menu opening closes the other menus of its window)
                t.extra = extraLayer.createObject(IslandState.body, {
                    width: IslandState.body.menuLayer.width,
                    height: IslandState.body.menuLayer.height
                });
                anchorAt(200, 120, 80, 22);
                return open(3, false);
            },
            () => {
                ok("rebuilt: the old layer shows it too", t.extra.layer.menu.shown, t.extra.layer.menu.shown);
                t.extra.destroy();
                t.extra = null;
                return waitFor(() => !IslandState.menuShown, 3000, "the menu closed with its layer");
            },
            () => {
                ok("rebuilt: menuShown off, no spec", !IslandState.menuShown && IslandState.menuSpec === null, [IslandState.menuShown, IslandState.menuSpec]);
                ok("rebuilt: the remaining layer's menu closed", !menu().shown);
            }
        ]
    }

    Component {
        id: extraLayer

        Window {
            readonly property alias layer: l

            visible: true

            MenuLayer {
                id: l

                anchors.fill: parent
            }
        }
    }

    Component {
        id: anchorItem

        Item {}
    }

    // An item of the island that counts its presses
    Component {
        id: clickTarget

        MouseArea {
            property int presses: 0

            onPressed: presses++
        }
    }

    Component {
        id: testCase

        TestCase {
            name: "menu"
            when: false
        }
    }

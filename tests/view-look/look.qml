    // tests/view-look: the Look panel, the wallpaper's and the display's
    // sections (cut into the gallery shell by test.sh; `root`, `body`,
    // `screen` and `pointer` are the gallery's). Brightness is the
    // gallery's fake: its `calls` list what the sections asked for.
    Runner {
        id: t

        property bool shown: false

        prefix: "look: "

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

        function panel(): var {
            return body.item.panels["look"];
        }

        function menu(): var {
            return body.item.menuLayer.menu;
        }

        // A section by its name (look.wallpaper, look.display,
        // look.keyboard), or null
        function section(name: string): var {
            return find(panel(), name);
        }

        // The present sections' names, top to bottom; the lead's
        function present(): var {
            return ["look.wallpaper", "look.keyboard", "look.display"].filter(n => section(n)?.present ?? false);
        }

        function lead(): var {
            return present().find(n => section(n).lead) ?? "";
        }

        // A section's LevelRows, top to bottom
        function rows(name: string): var {
            return pieces(section(name), "LevelRow").filter(r => r.visible).sort((a, b) => a.mapToItem(null, 0, 0).y - b.mapToItem(null, 0, 0).y);
        }

        // A row's link button
        function link(row: var): var {
            return pieces(row, "IconButton").find(b => b.visible) ?? null;
        }

        function texts(entries: var): var {
            return Array.from(entries).map(e => e.text);
        }

        function checked(entries: var): var {
            return Array.from(entries).filter(e => e.checkState === Qt.Checked).map(e => e.text);
        }

        // The fake's calls of `fn`, as [label, value]
        function callsOf(fn: string): var {
            return Brightness.calls.filter(c => c.fn === fn).map(c => c.args);
        }

        // The keyboard focus is in `item` (it or an item inside)
        function holds(item: var): bool {
            for (let f = item?.Window.activeFocusItem ?? null; f !== null; f = f.parent) {
                if (f === item)
                    return true;
            }
            return false;
        }

        function key(k: int, mods: int): void {
            pointer.keyClick(k, mods ?? Qt.NoModifier);
        }

        function round2(x: real): real {
            return Math.round(x * 100) / 100;
        }

        steps: [
            // Sections: both modules on: the wallpaper the pinned lead, the
            // display under it
            () => scene("display/default"),
            () => {
                check("sections: both on", present(), ["look.wallpaper", "look.display"]);
                check("sections: the wallpaper leads", lead(), "look.wallpaper");
                check("sections: a laptop's keyboard not present without a keyboard light", section("look.keyboard")?.present ?? false, false);
                check("sections: the look panel on", IslandState.enabled("look"), true);
                return scene("display/laptop");
            },
            () => {
                check("sections: a laptop", present(), ["look.wallpaper", "look.keyboard", "look.display"]);
                const kb = rows("look.keyboard")[0];
                check("ticks: the keyboard light's steps as ticks", kb?.control?.steps, 3);
                check("ticks: the value names the step", kb?.valueText, "Low");
                return scene("look/display-off");
            },
            () => {
                check("display off: the wallpaper alone", present(), ["look.wallpaper"]);
                check("display off: it leads", lead(), "look.wallpaper");
                return scene("look/wallpaper-off");
            },
            () => {
                check("wallpaper off: the display alone", present(), ["look.display"]);
                check("wallpaper off: the display leads", lead(), "look.display");
                return scene("look/wallpaper-off-laptop");
            },
            () => {
                check("wallpaper off, laptop: keyboard then display", present(), ["look.keyboard", "look.display"]);
                check("wallpaper off, laptop: the keyboard leads", lead(), "look.keyboard");
                return scene("look/wallpaper-off-none");
            },
            () => {
                check("wallpaper off, nothing to adjust: the display section stays", present(), ["look.display"]);
                check("wallpaper off, nothing to adjust: why", piece(section("look.display"), "EmptyState")?.visible, true);
                return scene("look/display-off", {
                    settings: {
                        display: {
                            enable: false
                        },
                        wallpaper: {
                            enable: false
                        }
                    },
                    steps: []
                });
            },
            () => {
                check("both off: the look panel off", IslandState.enabled("look"), false);
                // Linked: DELL and Built-in linked, LG not
                return scene("display/linked");
            },
            () => {
                const r = rows("look.display");
                check("linked: three rows, the island's first", r.map(x => x.title), ["DELL U2720Q", "Built-in · eDP-1", "LG HDR 4K · DP-2"]);
                check("linked: the link lit on the linked rows", r.map(x => link(x)?.active), [true, true, false]);
                // DELL from 0.7 to 0.8: Built-in from 0.55 by the same 0.1
                Brightness.calls = [];
                r[0].moved(0.8);
                check("linked: the linked rows move by the same delta", callsOf("setLevel").map(a => [a[0], round2(a[1])]).sort(), [["Built-in", 0.65], ["DELL U2720Q", 0.8]]);
                // LG unlinked: only itself
                Brightness.calls = [];
                r[2].moved(0.5);
                check("linked: an unlinked row moves alone", callsOf("setLevel").map(a => [a[0], round2(a[1])]), [["LG HDR 4K", 0.5]]);
                // Its link button links it
                Brightness.calls = [];
                pointer.mouseClick(link(r[2]));
                check("linked: the link button links its display", callsOf("setLinked"), [["LG HDR 4K", true]]);
                return scene("wallpaper/two-screens");
            },
            () => {
                // The screen Chip opens its Menu
                const w = section("look.wallpaper");
                check("screens: on the island's monitor", w.target, "GALLERY-1");
                w.openScreens();
                return waitFor(() => menu().shown, 3000, "the screens' Menu");
            },
            () => {
                const w = section("look.wallpaper");
                const chip = find(w, "screens");
                const m = menu();
                check("screens: the Menu's anchor is the chip", IslandState.menuSpec?.anchorItem === chip, true);
                check("screens: All screens, then each monitor", texts(m.items), ["All screens", "DELL U2720Q", "LG HDR 4K"]);
                check("screens: the current one checked", checked(m.items), ["DELL U2720Q"]);
                check("screens: the chip lit", chip.menuOpen, true);
                m.pick(2);
                return waitFor(() => !IslandState.menuShown, 3000, "the Menu closed by the pick");
            },
            () => {
                const w = section("look.wallpaper");
                check("screens: a pick sets the target", w.target, "DP-2");
                check("screens: the chip names it", find(w, "screens").text, "LG HDR 4K");
                // Tab: the strip, the Chip, the levels
                return waitFor(() => w.focusTarget.activeFocus, 3000, "the strip with the keys");
            },
            () => {
                key(Qt.Key_Tab);
                const chip = find(section("look.wallpaper"), "screens");
                return waitFor(() => chip.activeFocus, 3000, "Tab: the Chip");
            },
            () => {
                key(Qt.Key_Tab);
                const r = rows("look.display");
                return waitFor(() => r[0].control.activeFocus, 3000, "Tab: the Chip to the first level");
            },
            () => scene("display/laptop"),
            () => {
                const w = section("look.wallpaper");
                return waitFor(() => w.focusTarget.activeFocus, 3000, "laptop: the strip with the keys");
            },
            () => {
                key(Qt.Key_Tab);
                const kb = rows("look.keyboard")[0];
                return waitFor(() => kb.control.activeFocus, 3000, "Tab: the strip to the keyboard light");
            },
            () => {
                key(Qt.Key_Tab);
                const d = rows("look.display")[0];
                return waitFor(() => d.control.activeFocus, 3000, "Tab: the keyboard light to the display");
            },
            () => {
                key(Qt.Key_Tab, Qt.ShiftModifier);
                const kb = rows("look.keyboard")[0];
                return waitFor(() => kb.control.activeFocus, 3000, "Shift+Tab: back to the keyboard light");
            },
            () => {
                key(Qt.Key_Tab, Qt.ShiftModifier);
                const w = section("look.wallpaper");
                return waitFor(() => w.focusTarget.activeFocus, 3000, "Shift+Tab: back to the strip");
            },
            // Typing a level: the display's value, 35 sets 0.35
            () => scene("display/default"),
            () => {
                section("look.display").editLevel();
                return hold(200);
            },
            () => {
                const field = piece(rows("look.display")[0], "NumberField");
                check("typing: selected for typing", field?.editing, true);
                check("typing: the field keeps the keys", holds(field), true);
                Brightness.calls = [];
                field.type("35");
                field.accept();
                check("typing: 35 sets 0.35", callsOf("setLevel"), [["DELL U2720Q", 0.35]]);
                return scene("display/keyboard-many");
            },
            () => {
                const kb = rows("look.keyboard")[0];
                const field = piece(kb, "NumberField");
                check("typing: a keyboard light with many levels types", field?.visible, true);
                kb.edit();
                Brightness.calls = [];
                field.type("40");
                field.accept();
                check("typing: 40 sets the keyboard light to 0.4", callsOf("setLevel"), [["Keyboard", 0.4]]);
                return scene("display/laptop");
            },
            () => {
                const field = piece(rows("look.keyboard")[0], "NumberField");
                check("typing: steps don't type", field?.visible ?? false, false);
                // The brightness peek: a click opens the Look panel
                return scene("peek/brightness");
            },
            () => {
                check("peek: a brightness peek", [IslandState.mode, IslandState.peekKind], ["peek", "brightness"]);
                IslandState.openPeekTarget("");
                return waitFor(() => IslandState.mode === "look", 3000, "the peek's click opening look");
            },
            () => {
                check("peek: the Look panel open", IslandState.mode, "look");
            }
        ]
    }

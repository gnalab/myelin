    // tests/view-listen: the sound and media panels (cut into the gallery
    // shell by test.sh; `root`, `body`, `screen` and `pointer` are the
    // gallery's). Audio and Media are the gallery's fakes: their `calls`
    // list what the views asked for.
    Runner {
        id: t

        property bool shown: false

        prefix: "listen: "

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

        function menu(): var {
            return body.item.menuLayer.menu;
        }

        // The entries' texts; the checked ones' texts
        function texts(entries: var): var {
            return Array.from(entries).map(e => e.text);
        }

        function checked(entries: var): var {
            return Array.from(entries).filter(e => e.checkState === Qt.Checked).map(e => e.text);
        }

        // The fake's last call: [fn, ...args]
        function last(fake: var): var {
            const c = fake.calls[fake.calls.length - 1];
            return c ? [c.fn].concat(c.args) : null;
        }

        // An app's row (its ListBox delegate) in the sound panel
        function appRow(app: string): var {
            const l = piece(panel("sound"), "ListBox", "apps");
            for (let i = 0; i < l.count; i++) {
                const row = l.itemAtIndex(i);
                if (row?.modelData === app)
                    return row;
            }
            return null;
        }

        // `a` and `b` (items) overlap across, in the window
        function overlapX(a: var, b: var): bool {
            const pa = a.mapToItem(null, 0, 0).x, pb = b.mapToItem(null, 0, 0).x;
            return pa < pb + b.width && pb < pa + a.width;
        }

        steps: [
            // Typing a level: 35 sets the volume to 0.35; past the top it
            // is the top; an app's too
            () => scene("sound/default"),
            () => {
                const p = panel("sound");
                const volume = pieces(p, "LevelRow")[0];
                const field = piece(volume, "NumberField");
                ok("typing: the volume's value is a field", field !== null && field.visible, field?.visible);
                check("typing: in percent", [field?.value, field?.unit], [62, "%"]);
                Audio.calls = [];
                p.editVolume();
                check("typing: selected for typing", field.editing, true);
                field.type("35");
                field.accept();
                check("typing: 35 sets 0.35", last(Audio), ["setVolume", 0.35]);
                check("typing: done", field.editing, false);
                field.type("999");
                field.accept();
                check("typing: past the top, the top", last(Audio), ["setVolume", Audio.max]);
                const app = appRow("Firefox").row;
                app.field.type("20");
                app.field.accept();
                check("typing: an app's level", last(Audio), ["setAppVolume", "Firefox", 0.2]);
            },
            // sound.hide leaves outputs out of the Menu, by node name or by
            // the name they show in any case; the one in use stays
            () => scene("sound/bluetooth", {
                    settings: {
                        sound: {
                            hide: ["alsa_output.pci-0000_01_00.1.hdmi-stereo", "SCARLETT 2i2 usb", "WH-1000XM4"]
                        }
                    }
                }),
            () => {
                piece(panel("sound"), "Chip", "outputs").click();
                return waitFor(() => menu().shown, 3000, "hide: the outputs' Menu");
            },
            () => {
                check("hide: the hidden outputs left out, the one in use kept", texts(menu().items), ["Built-in Audio Analog Stereo", "WH-1000XM4"]);
                IslandState.closeMenu();
                return waitFor(() => !IslandState.menuShown, 3000, "hide: the Menu closed");
            },
            // The output chip opens the outputs as the island's Menu under
            // it (manySinks: four outputs, the headset in use)
            () => scene("sound/bluetooth"),
            () => {
                const chip = piece(panel("sound"), "Chip", "outputs");
                ok("outputs: the chip has a chevron", chip?.chevron === true, chip?.chevron);
                check("outputs: no menu yet", IslandState.menuShown, false);
                chip.click();
                return waitFor(() => menu().shown, 3000, "the outputs' Menu");
            },
            () => {
                const chip = piece(panel("sound"), "Chip", "outputs");
                const m = menu();
                check("outputs: the Menu's anchor is the chip", IslandState.menuSpec?.anchorItem === chip, true);
                check("outputs: one entry per output", texts(m.items), Audio.sinks.map(n => n.description));
                check("outputs: the one in use checked", checked(m.items), ["WH-1000XM4"]);
                check("outputs: its battery as detail", m.items[1].detail, "80%");
                check("outputs: the chip lit while it shows", chip.menuOpen, true);
                const below = m.mapToItem(null, 0, 0).y >= chip.mapToItem(null, 0, chip.height).y;
                ok("outputs: the Menu under the chip", below, [m.mapToItem(null, 0, 0).y, chip.mapToItem(null, 0, chip.height).y]);
                // A pick: the Scarlett becomes the default
                Audio.calls = [];
                m.pick(2);
                return waitFor(() => !IslandState.menuShown, 3000, "the Menu closed by the pick");
            },
            () => {
                const chip = piece(panel("sound"), "Chip", "outputs");
                check("outputs: a pick sets the default output", last(Audio)?.map(a => a?.name ?? a), ["setDefaultSink", Audio.sinks[2].name]);
                check("outputs: once", Audio.calls.length, 1);
                check("outputs: the chip not lit once it closed", chip.menuOpen, false);
                // Play on: a right click on Firefox's row, 60 px in
                const row = appRow("Firefox");
                ok("playon: Firefox has a row", row !== null);
                Audio.calls = [];
                pointer.mouseClick(row, 60, row.height / 2, Qt.RightButton);
                return waitFor(() => menu().shown, 3000, "Play on's Menu");
            },
            () => {
                const m = menu();
                const row = appRow("Firefox");
                const anchor = IslandState.menuSpec?.anchorItem;
                ok("playon: the Menu at the app's row", anchor !== null && anchor.parent === row, anchor?.parent);
                check("playon: where the click was", Math.round(anchor.mapToItem(row, 0, 0).x), 60);
                check("playon: \"Play on\" its first line", m.items[0].text, "Play on");
                check("playon: that line takes no pick", m.usable(0), false);
                check("playon: that line is the Menu's title", m.items[0].isTitle, true);
                check("playon: then the outputs", texts(m.items).slice(1), Audio.sinks.map(n => n.description));
                check("playon: the app's output checked", checked(m.items), [Audio.appOutput("Firefox").description]);
                check("playon: the menu opens on it", m.current, 2);
                check("playon: nothing asked yet", Audio.calls, []);
                m.pick(3);
                return waitFor(() => !IslandState.menuShown, 3000, "the Menu closed by the pick");
            },
            () => {
                check("playon: a pick moves the app's stream", last(Audio)?.map(a => a?.name ?? a), ["playOn", "Firefox", Audio.sinks[2].name]);
                check("playon: the default output stays", Audio.calls.some(c => c.fn === "setDefaultSink"), false);
                // The pointer on an app's name: its row doesn't light
                const row = appRow("Firefox");
                pointer.mouseMove(row, 60, row.height / 2);
                return hold(2 * Theme.hoverIn + 100);
            },
            () => {
                const row = appRow("Firefox");
                const lit = pieces(row, "HoverFill").filter(h => h.visible && h.shown && h.opacity > 0);
                check("rows: an app's row never lights", lit.length, 0);
                check("rows: no row fill of its own", findAll(row, x => x.piece === "ItemRow" || x.piece === "SelectionFill").length, 0);
                // On its toggle, only the toggle lights
                const toggle = piece(row, "IconButton");
                pointer.mouseMove(toggle, toggle.width / 2, toggle.height / 2);
                return waitFor(() => toggle.hovered, 3000, "the pointer on the toggle");
            },
            () => {
                const row = appRow("Firefox");
                const toggle = piece(row, "IconButton");
                const lit = pieces(row, "HoverFill").filter(h => h.visible && h.shown);
                ok("rows: the toggle lights, nothing else", lit.length === 1 && toggle.children.includes(lit[0]), lit.length);
                pointer.mouseMove(screen, -40, -40);
                // A menu goes when the island switches to another panel
                piece(panel("sound"), "Chip", "outputs").click();
                return waitFor(() => IslandState.menuShown, 3000, "the outputs' Menu");
            },
            () => {
                IslandState.open("media", false);
                return waitFor(() => IslandState.mode === "media", 3000, "the media panel");
            },
            () => {
                check("switch: the menu closed with the panel", IslandState.menuShown, false);
                check("switch: no menu shows", menu().shown, false);
                check("switch: menuOpen off", IslandState.menuOpen, false);
            },
            // Long player names: the last chips fold into +2 by width (the
            // design's chips-long), clear of the transport
            () => scene("media/chips-long"),
            () => {
                const p = panel("media");
                const row = piece(p, "FoldRow", "players");
                check("chips: chips-long folds the last two", row.folded.map(e => e.text), ["Chromium (Profile 2)", "Celluloid Video Player"]);
                const chips = pieces(row, "Chip").filter(c => c.visible);
                check("chips: two chips and +2", chips.map(c => c.text), ["Spotify", "Firefox Developer Edition", "+2"]);
                const previous = pieces(p, "IconButton").find(b => b.name === "Previous");
                ok("chips: clear of the transport", chips.every(c => !overlapX(c, previous)) && row.mapToItem(null, row.width, 0).x <= previous.mapToItem(null, 0, 0).x, row.width);
                check("chips: the current one lit", chips.filter(c => c.active).map(c => c.text), ["Spotify"]);
            },
            // Past media.players: three chips and the rest in "+5"; its Menu
            // under it, each player's state as detail
            () => scene("media/more"),
            () => {
                const p = panel("media");
                const row = piece(p, "FoldRow", "players");
                const chips = pieces(row, "Chip").filter(c => c.visible);
                check("chips: media.players chips and +5", chips.map(c => c.text), ["Spotify", "Firefox", "mpv", "+5"]);
                Media.calls = [];
                chips[3].click();
                return waitFor(() => menu().shown, 3000, "the players' Menu");
            },
            () => {
                const p = panel("media");
                const row = piece(p, "FoldRow", "players");
                const m = menu();
                const more = pieces(row, "Chip").find(c => c.visible && c.text === "+5");
                check("chips: the Menu under +5", IslandState.menuSpec?.anchorItem === more, true);
                check("chips: the row's own Menu stays shut", row.menu.shown, false);
                check("chips: the folded players in it", texts(m.items), row.folded.map(e => e.text));
                check("chips: each with its state", Array.from(m.items).map(e => e.detail), row.folded.map(e => e.player.isPlaying ? "playing" : Media.stopped(e.player) ? "stopped" : "paused"));
                ok("chips: a playing one says so", Array.from(m.items).some(e => e.detail === "playing"));
                const signal = Array.from(m.items).findIndex(e => e.text === "Signal");
                m.pick(signal);
                return waitFor(() => !IslandState.menuShown, 3000, "the Menu closed by the pick");
            },
            () => {
                const c = Media.calls[Media.calls.length - 1];
                check("chips: a pick selects that player", c ? [c.fn, c.args[0].identity] : null, ["select", "Signal"]);
            },
            // The time under the pointer in the elapsed time's place
            () => scene("media/playing"),
            () => {
                const p = panel("media");
                const bar = piece(p, "SeekBar");
                pointer.mouseMove(bar, bar.width * 0.2, bar.height / 2);
                return waitFor(() => bar.pointerValue >= 0, 3000, "the pointer on the seek bar");
            },
            () => {
                const p = panel("media");
                const bar = piece(p, "SeekBar");
                const length = Media.player.length;
                const want = p.clock(bar.pointerValue * length);
                const elapsed = pieces(p, "Label").find(l => l.text === want && l.tone === "accent") ?? null;
                ok("seek: the pointer's time in the elapsed slot, in the accent", elapsed !== null, want);
                ok("seek: left of the total", elapsed !== null && elapsed.mapToItem(null, 0, 0).x < bar.mapToItem(null, bar.width / 2, 0).x);
                check("seek: nothing floats over the bar", pieces(bar, "Label").length, 0);
                pointer.mouseMove(screen, -40, -40);
                return waitFor(() => bar.pointerValue < 0, 3000, "the pointer gone");
            },
            () => {
                const p = panel("media");
                ok("seek: the elapsed time back in the plain ink", pieces(p, "Label").some(l => l.text === p.clock(p.elapsed) && l.tone === ""));
            }
        ]
    }

import qs.ui.controls
import qs.ui.patterns
import qs.ui.widgets

// tests/view-listen, cut into the gallery shell (`root`, `body`, `screen`, `pointer` are the gallery's).
// Audio and Media are the gallery's fakes: `calls` lists what the views asked.
GalleryRunner {
    id: t

    prefix: "listen: "
    gallery: root
    body: body
    pointer: pointer

    // The fake's last call: [fn, ...args]
    function last(fake: var): var {
        const c = fake.calls[fake.calls.length - 1];
        return c ? [c.fn].concat(c.args) : null;
    }

    function appRow(app: string): var {
        const l = piece(panel("sound"), ListBox, "apps");
        for (let i = 0; i < l.count; i++) {
            const row = l.itemAtIndex(i);
            if (row?.modelData === app)
                return row;
        }
        return null;
    }

    // The sound panel's height with no apps
    property real base: 0

    // The media panel shows its LIVE tag
    function live(): bool {
        return pieces(panel("media"), Pill).some(x => x.visible && x.text === "LIVE");
    }

    // `a` and `b` (items) overlap across, in the window
    function overlapX(a: var, b: var): bool {
        const pa = a.mapToItem(null, 0, 0).x, pb = b.mapToItem(null, 0, 0).x;
        return pa < pb + b.width && pb < pa + a.width;
    }

    steps: [
        // The apps' list takes the room under the volume and the chip, cut mid-row; keys reach its last app
        () => scene("sound/apps-many", {
                settings: {
                    island: {
                        scale: 1.5
                    }
                }
            }), () => {
            const p = panel("sound");
            const l = piece(p, ListBox, "apps");
            check("apps: the list's room is the panel's level", l.room, p.listRoom);
            ok("apps: the list in it, scrolling", l.scrolls && l.height === l.heightIn(p.listRoom), [l.scrolls, l.height, p.listRoom]);
            check("apps: a row and a row gap apart", Math.round(l.itemAtIndex(1).y - l.itemAtIndex(0).y), Theme.rowHeight + Theme.rowGap);
            p.focusAt(p.rows().length - 1);
            return waitFor(() => {
                const last = l.itemAtIndex(l.count - 1);
                return last !== null && inView(l, last) && inView(p.bodyScroll.flick, last);
            }, 3000, "apps: the last app in view");
        }, () => {
            const l = piece(panel("sound"), ListBox, "apps");
            ok("apps: the last app's slider has the keyboard", l.itemAtIndex(l.count - 1).row.control.activeFocus);
            ok("apps: the list scrolled to it", l.contentY > l.originY, l.contentY);
        },
        // A typed level: 35 sets 0.35; past the top the top; an app's too
        () => scene("sound/default"), () => {
            const p = panel("sound");
            const volume = pieces(p, LevelRow)[0];
            const field = piece(volume, NumberField);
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
            // Every level is a row: one row high, its content at the row inset
            const at = x => Math.round(x.mapToItem(p, 0, 0).x);
            check("rows: the volume and an app one row high", [volume.height, app.height], [Theme.rowHeight, Theme.rowHeight]);
            check("rows: the volume's and an app's slider at the row inset", [at(piece(volume, Slider)) - at(volume) >= Theme.rowPadding, at(app.contentItem) - at(app)], [true, Theme.rowPadding]);
            // A level's value ends on the end column, as an ItemRow's end does
            const right = x => Math.round(x.mapToItem(p, x.width, 0).x);
            check("rows: the values' text on the end column", [volume, app].map(r => right(piece(r.field, Label)) - (right(r) - Theme.rowPadding)), [0, 0]);
            app.field.type("20");
            app.field.accept();
            check("typing: an app's level", last(Audio), ["setAppVolume", "Firefox", 0.2]);
        },
        // The body's groups: the first at its top, a Divider between two and nothing else
        () => scene("sound/everything-mic"), () => {
            const p = panel("sound");
            const top = x => Math.round(x.mapToItem(p.bodyScroll.flick.contentItem, 0, 0).y);
            const groups = p.bodyScroll.groups;
            const rules = pieces(p.bodyScroll, Divider).filter(d => d.visible);
            check("groups: microphone and apps", groups.map(s => s.title), ["Microphone", "Apps"]);
            check("groups: one Divider, between them", rules.map(d => [top(d), top(d) + Math.round(d.height)]), [[top(groups[0]) + Math.round(groups[0].height), top(groups[1])]]);
            check("groups: the first at the top", top(groups[0]), 0);
        },
        // sound.hide by node or shown name, any case; the one in use stays
        () => scene("sound/bluetooth", {
                settings: {
                    sound: {
                        hide: ["alsa_output.pci-0000_01_00.1.hdmi-stereo", "SCARLETT 2i2 usb", "WH-1000XM4"]
                    }
                }
            }), () => {
            piece(panel("sound"), Chip, "outputs").click();
            return waitFor(() => menu().shown, 3000, "hide: the outputs' Menu");
        }, () => {
            check("hide: the hidden outputs left out, the one in use kept", texts(menu().items), ["Built-in Audio Analog Stereo", "WH-1000XM4"]);
            IslandState.closeMenu();
            return waitFor(() => !IslandState.menuShown, 3000, "hide: the Menu closed");
        },
        // The output chip opens the outputs as a Menu (manySinks: four, the headset in use)
        () => scene("sound/bluetooth"), () => {
            const chip = piece(panel("sound"), Chip, "outputs");
            ok("outputs: the chip has a chevron", chip?.chevron === true, chip?.chevron);
            check("outputs: no menu yet", IslandState.menuShown, false);
            chip.click();
            return waitFor(() => menu().shown, 3000, "the outputs' Menu");
        }, () => {
            const chip = piece(panel("sound"), Chip, "outputs");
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
        }, () => {
            const chip = piece(panel("sound"), Chip, "outputs");
            check("outputs: a pick sets the default output", last(Audio)?.map(a => a?.name ?? a), ["setDefaultSink", Audio.sinks[2].name]);
            check("outputs: once", Audio.calls.length, 1);
            check("outputs: the chip not lit once it closed", chip.menuOpen, false);
            // Play on: a right click on Firefox's row, 60 px in
            const row = appRow("Firefox");
            ok("playon: Firefox has a row", row !== null);
            Audio.calls = [];
            pointer.mouseClick(row, 60, row.height / 2, Qt.RightButton);
            return waitFor(() => menu().shown, 3000, "Play on's Menu");
        }, () => {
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
            check("playon: the output chip not lit by another menu", piece(panel("sound"), Chip, "outputs").menuOpen, false);
            check("playon: nothing asked yet", Audio.calls, []);
            m.pick(3);
            return waitFor(() => !IslandState.menuShown, 3000, "the Menu closed by the pick");
        }, () => {
            check("playon: a pick moves the app's stream", last(Audio)?.map(a => a?.name ?? a), ["playOn", "Firefox", Audio.sinks[2].name]);
            check("playon: the default output stays", Audio.calls.some(c => c.fn === "setDefaultSink"), false);
            // The pointer on an app's name: its row doesn't light
            const row = appRow("Firefox");
            pointer.mouseMove(row, 60, row.height / 2);
            return hold(2 * Theme.hoverIn + 100);
        }, () => {
            const row = appRow("Firefox");
            const lit = pieces(row, HoverFill).filter(h => h.visible && h.shown && h.opacity > 0);
            check("rows: an app's row never lights", lit.length, 0);
            check("rows: no row fill of its own", findAll(row, x => x instanceof ItemRow || x instanceof SelectionFill).length, 0);
            // On its toggle, only the toggle lights
            const toggle = piece(row, IconButton);
            pointer.mouseMove(toggle, toggle.width / 2, toggle.height / 2);
            return waitFor(() => toggle.hovered, 3000, "the pointer on the toggle");
        }, () => {
            const row = appRow("Firefox");
            const toggle = piece(row, IconButton);
            const lit = pieces(row, HoverFill).filter(h => h.visible && h.shown);
            ok("rows: the toggle lights, nothing else", lit.length === 1 && toggle.background.children.includes(lit[0]), lit.length);
            pointer.mouseMove(screen, -40, -40);
            piece(panel("sound"), Chip, "outputs").click();
            return waitFor(() => IslandState.menuShown, 3000, "the outputs' Menu");
        }, () => {
            IslandState.open("media", false);
            return waitFor(() => IslandState.mode === "media", 3000, "the media panel");
        }, () => {
            check("switch: the menu closed with the panel", IslandState.menuShown, false);
            check("switch: no menu shows", menu().shown, false);
        },
        // Long player names: the last chips fold into +2 by width, clear of the transport
        () => scene("media/chips-long"), () => {
            const p = panel("media");
            const row = piece(p, FoldRow, "players");
            check("chips: chips-long folds the last two", row.folded.map(e => e.text), ["Chromium (Profile 2)", "Celluloid Video Player"]);
            const chips = pieces(row, Chip).filter(c => c.visible);
            check("chips: two chips and +2", chips.map(c => c.text), ["Spotify", "Firefox Developer Edition", "+2"]);
            const previous = pieces(p, IconButton).find(b => b.name === "Previous");
            ok("chips: clear of the transport", chips.every(c => !overlapX(c, previous)) && row.mapToItem(null, row.width, 0).x <= previous.mapToItem(null, 0, 0).x, row.width);
            check("chips: the current one lit", chips.filter(c => c.active).map(c => c.text), ["Spotify"]);
        },
        // Past media.players: three chips, the rest in "+5" with each player's state as detail
        () => scene("media/more"), () => {
            const p = panel("media");
            const row = piece(p, FoldRow, "players");
            const chips = pieces(row, Chip).filter(c => c.visible);
            check("chips: media.players chips and +5", chips.map(c => c.text), ["Spotify", "Firefox", "mpv", "+5"]);
            Media.calls = [];
            chips[3].click();
            return waitFor(() => menu().shown, 3000, "the players' Menu");
        }, () => {
            const p = panel("media");
            const row = piece(p, FoldRow, "players");
            const m = menu();
            const more = pieces(row, Chip).find(c => c.visible && c.text === "+5");
            check("chips: the Menu under +5", IslandState.menuSpec?.anchorItem === more, true);
            check("chips: the row's own Menu stays shut", row.menu.shown, false);
            check("chips: the folded players in it", texts(m.items), row.folded.map(e => e.text));
            check("chips: each with its state", Array.from(m.items).map(e => e.detail), row.folded.map(e => e.player.isPlaying ? "playing" : Media.stopped(e.player) ? "stopped" : "paused"));
            ok("chips: a playing one says so", Array.from(m.items).some(e => e.detail === "playing"));
            const signal = Array.from(m.items).findIndex(e => e.text === "Signal");
            m.pick(signal);
            return waitFor(() => !IslandState.menuShown, 3000, "the Menu closed by the pick");
        }, () => {
            const c = Media.calls[Media.calls.length - 1];
            check("chips: a pick selects that player", c ? [c.fn, c.args[0].identity] : null, ["select", "Signal"]);
        }, () => scene("media/playing"), () => {
            const p = panel("media");
            const bar = piece(p, SeekBar);
            // The transport is the panel's footer, the body's gap above it
            ok("footer: the transport is the footer", p.footer !== null && pieces(p.footer, IconButton).some(b => b.name === "Next"), String(p.footer));
            check("footer: the body's gap above it", Math.round(p.footer.mapToItem(p, 0, 0).y - p.bodyScroll.mapToItem(p, 0, 0).y - p.bodyScroll.height), Theme.groupGap);
            pointer.mouseMove(bar, bar.width * 0.2, bar.height / 2);
            return waitFor(() => bar.pointerValue >= 0, 3000, "the pointer on the seek bar");
        }, () => {
            const p = panel("media");
            const bar = piece(p, SeekBar);
            const length = Media.player.length;
            const want = piece(p, MediaCard).clock(bar.pointerValue * length);
            const elapsed = pieces(p, Label).find(l => l.text === want && l.tone === "accent") ?? null;
            ok("seek: the pointer's time in the elapsed slot, in the accent", elapsed !== null, want);
            ok("seek: left of the total", elapsed !== null && elapsed.mapToItem(null, 0, 0).x < bar.mapToItem(null, bar.width / 2, 0).x);
            check("seek: nothing floats over the bar", pieces(bar, Label).length, 0);
            pointer.mouseMove(screen, -40, -40);
            return waitFor(() => bar.pointerValue < 0, 3000, "the pointer gone");
        }, () => {
            const p = panel("media");
            ok("seek: the elapsed time back in the plain ink", pieces(p, Label).some(l => l.text === piece(p, MediaCard).clock(p.elapsed) && l.tone === ""));
        },
        // The play button lights under the pointer, a click toggles, the keyboard stays with the panel
        () => scene("media/playing"), () => {
            const disc = find(panel("media"), x => x.name === "Pause" && x.icon?.name === "pause");
            ok("disc: the play button shows Pause", disc !== null);
            pointer.mouseMove(disc, disc.width / 2, disc.height / 2);
            return waitFor(() => disc.hovered, 2000, "the pointer on the disc");
        }, () => {
            const p = panel("media");
            const disc = find(p, x => x.name === "Pause" && x.icon?.name === "pause");
            ok("disc: the pointer lights it", pieces(disc, HoverFill).some(h => h.shown));
            Media.calls = [];
            pointer.mouseClick(disc, disc.width / 2, disc.height / 2);
            check("disc: a click toggles playing", last(Media), ["togglePlaying"]);
            check("disc: the keyboard stays with the panel", [disc.activeFocus, p.activeFocus], [false, true]);
            pointer.mouseMove(screen, -40, -40);
        },
        // MediaCard: the text column top-aligned coverGap beside the art, its lines rowGap apart, the seek
        // groupGap under them, the times rowGap under the bar
        () => scene("media/playing"), () => {
            const card = piece(panel("media"), MediaCard);
            const art = piece(card, Picture);
            const title = piece(card, ScrollingLabel);
            const detail = pieces(card, Label).find(l => l.visible && l.text === card.detail) ?? null;
            const bar = piece(card, SeekBar);
            const total = pieces(card, Label).find(l => l.visible && l.text === card.clock(card.length)) ?? null;
            const top = x => Math.round(x.mapToItem(card, 0, 0).y);
            const bottom = x => Math.round(x.mapToItem(card, 0, x.height).y);
            check("card: the title top-aligned with the art", top(title), top(art));
            check("card: the text coverGap beside the art", Math.round(title.mapToItem(card, 0, 0).x - art.mapToItem(card, art.width, 0).x), Theme.coverGap);
            check("card: the detail rowGap under the title", detail ? top(detail) - bottom(title) : null, Theme.rowGap);
            check("card: the seek groupGap under the detail", detail ? top(bar) - bottom(detail) : null, Theme.groupGap);
            check("card: the times rowGap under the seek", total ? top(total) - bottom(bar) : null, Theme.rowGap);
        },
        // LIVE only while a track without a length plays: not for an idle player, a paused stream, no title
        () => scene("media/live"), () => {
            check("live: a playing stream without a length shows LIVE", t.live(), true);
            const card = piece(panel("media"), MediaCard);
            const pill = pieces(card, Pill).find(x => x.visible) ?? null;
            const detail = pieces(card, Label).find(l => l.visible && l.text === card.detail) ?? null;
            check("live: the tag groupGap under the detail", pill && detail ? Math.round(pill.mapToItem(card, 0, 0).y - detail.mapToItem(card, 0, detail.height).y) : null, Theme.groupGap);
        }, () => scene("media/idle-player"), () => {
            check("live: an idle player shows no LIVE", t.live(), false);
        }, () => scene("media/live", {
                world: {
                    media: {
                        players: [
                            {
                                identity: "Firefox",
                                title: "Lo-fi radio",
                                playing: false,
                                length: 0
                            }
                        ]
                    }
                }
            }), () => {
            check("live: a paused stream shows no LIVE", t.live(), false);
        }, () => scene("media/live", {
                world: {
                    media: {
                        players: [
                            {
                                identity: "mpv",
                                playing: true,
                                length: 0
                            }
                        ]
                    }
                }
            }), () => {
            check("live: playing without a title shows no LIVE", t.live(), false);
        },
        // "No output" hidden while the panel was closed leaves no room: the panel opens as tall as with no apps
        () => scene("sound/apps-none"), () => hold(500), () => {
            t.base = panel("sound").implicitHeight;
            return scene("sound/no-output");
        }, () => hold(500), () => {
            IslandState.close();
            return hold(700);
        }, () => {
            Fixture.apply({
                audio: {
                    streams: []
                }
            });
            return hold(300);
        }, () => {
            IslandState.open("sound", false);
            return hold(800);
        }, () => {
            check("room: No output hidden while closed leaves no room", panel("sound").implicitHeight, t.base);
        },
        // An app's level is its loudest stream's; muted only when all are (Sinks.js)
        () => scene("sound/default", {
                world: {
                    audio: {
                        streams: [
                            {
                                app: "Firefox",
                                volume: 0.3
                            },
                            {
                                app: "Firefox",
                                volume: 0.8,
                                muted: true
                            },
                            {
                                app: "Firefox",
                                volume: 0.5
                            },
                            {
                                app: "Signal",
                                volume: 0.4,
                                muted: true
                            },
                            {
                                app: "Signal",
                                volume: 0.2,
                                muted: true
                            }
                        ]
                    }
                }
            }), () => {
            check("streams: an app's level is its loudest stream's", Audio.appVolume("Firefox"), 0.8);
            check("streams: one muted stream of several leaves it unmuted", Audio.appMuted("Firefox"), false);
            check("streams: all muted: muted", Audio.appMuted("Signal"), true);
        }, () => scene("sound/default"), () => {
            const p = panel("sound");
            key(Qt.Key_F1);
            check("help: F1 shows the sound panel's keys", p.helpShown, true);
            Audio.calls = [];
            key(Qt.Key_M);
            check("help: m closes it", p.helpShown, false);
            check("help: m with the help open mutes nothing", Audio.calls, []);
            key(Qt.Key_M);
            check("help: m afterwards mutes", last(Audio), ["toggleMute"]);
        }]
}

    // tests/view-surfaces: the lock screen and the idle dim (design "Lock2";
    // cut into the gallery shell by test.sh; `root`, `body`, `screen` are the
    // gallery's)
    Runner {
        id: t

        property bool shown: false
        // Saved between steps
        property var seen: ({})

        prefix: "surfaces: "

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

        // The lock screen on the gallery's screen (LockContent)
        function lock(): var {
            return find(screen, x => x.unit !== undefined && x.line !== undefined);
        }
        function field(lc: var): var {
            return lc ? find(lc, x => x.bullets !== undefined && typeof x.restartBlink === "function") : null;
        }
        function line(lc: var): var {
            return lc ? find(lc, "lockLine") : null;
        }
        function caps(lc: var): var {
            return lc ? find(lc, "lockCaps") : null;
        }
        function yIn(item: var, top: var): real {
            return Math.round(item.mapToItem(top, 0, 0).y);
        }
        // What every lock scene checks: the sizes in L
        function sizes(name: string, lc: var, height: int): void {
            const f = field(lc);
            check(`${name}: L is the screen's height / 60`, lc ? lc.unit : null, height / 60);
            check(`${name}: the field 2.5 L tall`, f ? f.height : null, Math.round(2.5 * height / 60));
            check(`${name}: the field 22 L wide`, f ? f.width : null, Math.round(22 * height / 60));
        }

        steps: [
            // Sizes: L from the screen's height, island.scale left out
            () => scene("lock/prompt"),
            () => {
                const lc = lock();
                ok("prompt: a lock screen", lc !== null);
                sizes("1080", lc, 1080);
                const l = line(lc);
                check("prompt: the line empty", lc.line[0], "");
                t.seen.lineHeight = l ? l.height : -1;
                t.seen.fieldY = yIn(field(lc), lc);
                check("prompt: the line keeps its room, one line of 1.3 L", l ? l.height : null, Math.round(1.3 * lc.unit));
                ok("prompt: no Caps Lock glyph", !caps(lc).visible);
                // No ring anywhere: the lock has one face
                check("no ring item", findAll(screen, x => x.lit !== undefined && x.angle !== undefined).length, 0);
                check("no lock.input key", Settings.values.lock.input, undefined);
                // The column: its middle 3 L above the screen's, the line
                // counted with one line
                const top = find(lc, x => x.text === Clock.time && x.font.pixelSize === Math.round(5 * lc.unit));
                ok("prompt: the clock at 5 L", top !== null);
                if (top && l) {
                    const mid = (yIn(top, lc) + yIn(l, lc) + Math.round(1.3 * lc.unit)) / 2;
                    ok("prompt: the column's middle 3 L above the screen's, the line's room in it", Math.abs(mid - (lc.height / 2 - 3 * lc.unit)) <= 2, [mid, lc.height / 2 - 3 * lc.unit]);
                }
            },
            () => scene("lock/prompt", {
                world: {
                    lock: {
                        prompt: true
                    },
                    screen: {
                        width: 2560,
                        height: 1440
                    }
                }
            }),
            () => {
                const lc = lock();
                ok("1440: a lock screen", lc !== null && lc.height === 1440, lc ? lc.height : null);
                sizes("1440", lc, 1440);
            },
            () => scene("lock/scale-max"),
            () => {
                const lc = lock();
                check("island.scale 1.5: the scale is set", Settings.values.island.scale, 1.5);
                sizes("island.scale 1.5", lc, 1080);
            },
            () => scene("lock/scale-min"),
            () => sizes("island.scale 0.8", lock(), 1080),
            // The line: a message takes its room, nothing above moves
            () => scene("lock/message"),
            () => {
                const lc = lock();
                const l = line(lc);
                ok("message: in the line", lc.line[0] !== "" && l.text === lc.line[0], lc.line);
                check("message: one line", l.lineCount, 1);
                check("message: the line as tall as when empty", l.height, t.seen.lineHeight);
                check("message: the field where it was", yIn(field(lc), lc), t.seen.fieldY);
            },
            () => scene("lock/long-message"),
            () => {
                const lc = lock();
                const l = line(lc);
                ok("long message: wraps", l.lineCount > 1, l.lineCount);
                check("long message: the field where it was (it grows downward)", yIn(field(lc), lc), t.seen.fieldY);
                ok("long message: at most one and a half fields wide", l.width <= Math.round(33 * lc.unit), [l.width, 33 * lc.unit]);
            },
            // Checking: one word, no dots
            () => scene("lock/checking"),
            () => {
                const lc = lock();
                check("checking: the line", lc.line[0], "Checking");
                check("checking: the field where it was", yIn(field(lc), lc), t.seen.fieldY);
            },
            // Caps Lock said once: the glyph, the line free
            () => scene("lock/caps"),
            () => {
                const lc = lock();
                const c = caps(lc);
                ok("caps: the glyph in the field", c && c.visible, c ? c.visible : null);
                check("caps: the line empty", lc.line[0], "");
                check("caps: the line keeps its room", line(lc).height, t.seen.lineHeight);
            },
            () => scene("lock/caps-wrong"),
            () => {
                const lc = lock();
                ok("caps, wrong: the glyph stays", caps(lc).visible);
                check("caps, wrong: the line says it", lc.line[0], "Wrong password");
            },
            // The idle hole: the island's outline, where the island is
            () => scene("idle/countdown"),
            () => {
                const dim = find(screen, x => x.holePath !== undefined);
                const shape = find(body.item, x => x.geometry !== undefined && x.headerW !== undefined);
                ok("countdown: a dim and the island's shape", dim !== null && shape !== null);
                ok("countdown: the dim has a hole", dim.cut, dim.hole);
                ok("countdown: the hole is no rectangle (rounded corners)", dim.holePath.includes(" A "), dim.holePath);
                // The island's own numbers, the lip left out (a peek has none)
                const want = shape.geometry && dim.holePath !== "" ? outline.shape(shape.headerW, shape.headerH, shape.headerY, shape.cornerR, shape.filletR, 0, 0, 0, 0, 0).outline : "";
                ok("countdown: the hole's path is the island's outline", want !== "" && dim.holePath === want, [dim.holePath, want]);
                const at = shape.mapToItem(screen, 0, 0);
                const hole = dim.mapToItem(screen, dim.origin.x, dim.origin.y);
                ok("countdown: the hole where the island is", Math.abs(at.x - hole.x) < 0.5 && Math.abs(at.y - hole.y) < 0.5, [at.x, at.y, hole.x, hole.y]);
                ok("countdown: the island hangs from the edge (fillets in the hole)", shape.filletR > 0, shape.filletR);
            }
        ]
    }

    IslandShape.Outline {
        id: outline
    }

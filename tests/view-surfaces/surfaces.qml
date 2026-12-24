    // tests/view-surfaces, cut into the gallery shell (`root`, `body`, `screen` are the gallery's)
    GalleryRunner {
        id: t

        property var seen: ({})

        prefix: "surfaces: "
        gallery: root
        body: body
        pointer: pointer

        // The lock screen on the gallery's screen (LockContent)
        function lock(): var {
            return find(screen, x => x.lockUnit !== undefined && x.line !== undefined);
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
        function clock(lc: var): var {
            return lc ? find(lc, "lockClock") : null;
        }
        // What every lock scene checks: the sizes in L (lock.scale `scale`, 1 if left out)
        function sizes(name: string, lc: var, height: int, scale: var): void {
            const f = field(lc);
            const unit = height / 84 * (scale ?? 1);
            check(`${name}: L is the screen's height / 84 x lock.scale`, lc ? lc.lockUnit : null, unit);
            check(`${name}: the field 2.5 L tall`, f ? f.height : null, Math.round(2.5 * unit));
            check(`${name}: the field 22 L wide`, f ? f.width : null, Math.round(22 * unit));
            // Every text on the lock is a lock role, at its size in L
            const texts = lc ? findAll(lc, x => x instanceof Text) : [];
            check(`${name}: every text a lock role`, texts.filter(x => !(x.role in Theme.lockRoles)).map(x => x.text), []);
            check(`${name}: each at its role's size in L`, texts.map(x => [x.role, x.font.pixelSize]), texts.map(x => [x.role, Math.round(Theme.lockRoles[x.role]?.size * unit)]));
            const pic = lc ? find(lc, x => x.kind === "person") : null;
            check(`${name}: the picture 5 L round`, pic ? [pic.width, pic.height, pic.radius] : null, [Math.round(5 * unit), Math.round(5 * unit), Math.round(5 * unit) / 2]);
            const typed = f ? find(f, x => x instanceof Text && x.elide === Text.ElideLeft) : null;
            check(`${name}: bullets 0.15 L apart, the placeholder not spaced`, typed ? typed.font.letterSpacing : null, f && f.bullets > 0 ? Math.round(0.15 * unit) : 0);
            // A lock text with no line of its own is its font's line tall
            const metrics = Qt.createQmlObject("import QtQuick; FontMetrics {}", t);
            const own = texts.filter(x => x.role !== "lockSecondary").map(x => {
                metrics.font = x.font;
                return [x.role, x.height, Math.ceil(metrics.height)];
            });
            metrics.destroy();
            check(`${name}: one line each, the font's line tall`, own.map(r => [r[0], r[1]]), own.map(r => [r[0], r[2]]));
            check(`${name}: the clock 8 L, the line 0.9 L, the name 1 L`, [clock(lc)?.font.pixelSize, line(lc)?.font.pixelSize, find(lc, x => x.role === "lockName")?.font.pixelSize], [Math.round(8 * unit), Math.round(0.9 * unit), Math.round(unit)]);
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
                check("prompt: the line keeps its room, one line of 1.3 L", l ? l.height : null, Math.round(1.3 * lc.lockUnit));
                ok("prompt: no Caps Lock glyph", !caps(lc).visible);
                check("no ring item", findAll(screen, x => x.lit !== undefined && x.angle !== undefined).length, 0);
                check("no lock.input key", Settings.values.lock.input, undefined);
                // The column: its middle 3 L above the screen's, the line
                // counted with one line
                // The clock: its rest size scaled to 5 L, the date right under what it draws
                const top = clock(lc);
                const date = find(lc, x => x.role === "lockDate");
                check("prompt: the clock drawn at 5 L", top ? [top.text, Math.round(top.font.pixelSize * top.scale)] : null, [Clock.time, Math.round(5 * lc.lockUnit)]);
                const pic = find(lc, x => x.kind === "person");
                ok("prompt: the picture 4 L under the date", date && pic && Math.abs(pic.mapToItem(lc, 0, 0).y - date.mapToItem(lc, 0, date.height).y - Math.round(4 * lc.lockUnit)) <= 0.5, date && pic ? [pic.mapToItem(lc, 0, 0).y, date.mapToItem(lc, 0, date.height).y] : null);
                ok("prompt: the date under the clock's drawn bottom", top && date && Math.abs(yIn(date, lc) - top.mapToItem(lc, 0, top.height).y) <= 1, top && date ? [yIn(date, lc), top.mapToItem(lc, 0, top.height).y] : null);
                if (top && l) {
                    const mid = (yIn(top, lc) + yIn(l, lc) + Math.round(1.3 * lc.lockUnit)) / 2;
                    ok("prompt: the column's middle 3 L above the screen's, the line's room in it", Math.abs(mid - (lc.height / 2 - 3 * lc.lockUnit)) <= 2, [mid, lc.height / 2 - 3 * lc.lockUnit]);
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
            // lock.scale: L times it, the field with it
            () => scene("lock/scale-large"),
            () => {
                check("lock.scale 1.4: the scale is set", Settings.values.lock.scale, 1.4);
                sizes("lock.scale 1.4", lock(), 1080, 1.4);
            },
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
                ok("long message: at most one and a half fields wide", l.width <= Math.round(33 * lc.lockUnit), [l.width, 33 * lc.lockUnit]);
            },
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
            // At rest the first key only brings up the prompt; once it shows, keys type
            () => scene("lock/rest"),
            () => {
                const lc = lock();
                const c = clock(lc);
                const big = Math.round(8 * lc.lockUnit);
                check("rest: the clock at 8 L, not scaled", c ? [c.font.pixelSize, c.scale] : null, [big, 1]);
                // On its way up the clock is the same text scaled, not set again at each size
                const face = find(lc, x => x.clockScale !== undefined);
                face.progress = 0.5;
                check("moving: the clock keeps its rest size, drawn halfway to 5 L", c ? [c.font.pixelSize, Math.round(c.font.pixelSize * c.scale)] : null, [big, Math.round(big * (1 + 0.5 * (5 / 8 - 1)))]);
                face.progress = 0;
            },
            () => {
                const input = find(lock(), x => x.echoMode === TextInput.NoEcho);
                ok("rest: the field has the keys", input && input.activeFocus, input ? input.activeFocus : null);
                t.key(Qt.Key_Space);
                check("rest: a key types nothing", input ? input.text : null, "");
                t.key(Qt.Key_Return);
                check("rest: Enter types nothing", input ? input.text : null, "");
            },
            () => scene("lock/prompt"),
            () => {
                const input = find(lock(), x => x.echoMode === TextInput.NoEcho);
                t.key(Qt.Key_Space);
                check("prompt: a key types", input ? input.text : null, " ");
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

    IslandOutline {
        id: outline
    }

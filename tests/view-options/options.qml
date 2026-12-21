    // tests/view-options: the settings page's Advanced row, needs and units
    // (cut into the gallery shell by test.sh; `root`, `body`, `screen` and
    // `pointer` are the gallery's). Settings is the real one, a scenario's
    // settings and overrides loaded into it; what a step overrides it resets.
    Runner {
        id: t

        property bool shown: false
        // A row delegate kept across a value change (the groups not made
        // again)
        property var kept: null

        readonly property string lockGroup: "core:Lock and idle"

        prefix: "options: "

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

        function page(): var {
            return body.item.panels.settings;
        }

        // The page's row (its ListBox delegate) whose model matches
        function rowOf(match: var): var {
            const p = page();
            for (let i = 0; i < p.listBox.count; i++) {
                const row = p.listBox.itemAtIndex(i);
                if (row && match(row.modelData))
                    return row;
            }
            return null;
        }

        function keyRow(key: string): var {
            return rowOf(m => m.key === key);
        }

        function keysShown(): var {
            return page().results.filter(r => r.keys).map(r => r.key);
        }

        function fold(): var {
            return page().results.find(r => r.kind === "advanced") ?? null;
        }

        steps: [
            // The Advanced row: closed at the group's end, its count; Enter
            // opens and closes it, Right only opens; closed again on each
            // opening of the group
            () => scene("settings/lock"),
            () => {
                const p = page();
                const lock = ["lock.logindUnlock", "lock.checkTimeout", "lock.pam.directory", "lock.pam.service"];
                const f = fold();
                ok("advanced: an Advanced row", f !== null);
                check("advanced: at the group's end", p.results.indexOf(f), p.results.length - 1);
                check("advanced: its keys", f?.rows.map(r => r.key), lock);
                check("advanced: none of them shown", keysShown().filter(k => lock.includes(k)), []);
                const g = p.groups.find(x => x.id === t.lockGroup);
                check("advanced: the group's count leaves them out", g.rows.length, 9);
                const row = rowOf(m => m.kind === "advanced");
                check("advanced: the row", [row?.title, find(row, "rowCount")?.text, find(row, "chevron")?.path === Icons.chevronRight], ["Advanced", "4", true]);
                ok("advanced: no key path under it", row.subtitle === "");
                check("advanced: as tall as a key's row", row.height, keyRow("lock.clock")?.height);
                p.activate(f);
                return waitFor(() => keysShown().includes("lock.pam.service"), 3000, "the advanced keys");
            },
            () => {
                const p = page();
                check("advanced: open, its keys after it", keysShown().slice(-4), ["lock.logindUnlock", "lock.checkTimeout", "lock.pam.directory", "lock.pam.service"]);
                check("advanced: the chevron down", find(rowOf(m => m.kind === "advanced"), "chevron")?.path, Icons.chevronDown);
                p.activate(fold());
                return waitFor(() => !keysShown().includes("lock.pam.service"), 3000, "Enter closing it");
            },
            () => {
                const p = page();
                p.forward(fold());
                p.forward(fold());
                check("advanced: Right opens, never closes", p.advancedOpen, t.lockGroup);
                p.back();
                p.openGroup(t.lockGroup);
                check("advanced: closed again on opening the group", [p.advancedOpen, keysShown().includes("lock.logindUnlock")], ["", false]);
                return waitFor(() => rowOf(m => m.kind === "advanced") !== null, 3000, "the Advanced row");
            },
            () => {
                const p = page();
                // A click on the row opens it too
                rowOf(m => m.kind === "advanced").clicked();
                check("advanced: a click opens it", p.advancedOpen, t.lockGroup);
                // A search in the group finds advanced keys, no Advanced row
                p.foldAdvanced(false);
                p.field.setText("pam");
                return waitFor(() => p.query === "pam", 3000, "the search");
            },
            () => {
                const p = page();
                check("search: the group's advanced keys", keysShown(), ["lock.pam.directory", "lock.pam.service"]);
                ok("search: no Advanced row", fold() === null);
                // Across every group: an advanced key found; Right opens its
                // group with the Advanced row open, the row selected
                p.back();
                p.field.setText("logind");
                return waitFor(() => p.groupId === "" && p.results.some(r => r.key === "lock.logindUnlock"), 3000, "lock.logindUnlock found");
            },
            () => {
                const p = page();
                p.forward(p.results.find(r => r.key === "lock.logindUnlock"));
                check("search: Right opens the group, Advanced open", [p.groupId, p.advancedOpen], [t.lockGroup, t.lockGroup]);
                check("search: the row selected", p.results[p.selected]?.key, "lock.logindUnlock");
                // A changed advanced key counts on its group and its Advanced row
                Settings.setOverride("lock.checkTimeout", 30);
                p.back();
                return waitFor(() => rowOf(m => m.id === t.lockGroup) !== null, 3000, "the groups");
            },
            () => {
                const p = page();
                check("changed: the group counts an advanced key", find(rowOf(m => m.id === t.lockGroup), "changedCount")?.text, "1");
                p.openGroup(t.lockGroup);
                check("changed: so does the Advanced row", find(rowOf(m => m.kind === "advanced"), "changedCount")?.text, "1");
                Settings.resetOverride("lock.checkTimeout");
            },
            // A module that is off: its switch alone, its keys found by no
            // search; on, they are back; vpn.command.* hidden until
            // vpn.sources holds "command"
            () => scene("settings/module-off"),
            () => {
                const p = page();
                check("off: only its switch", keysShown(), ["vpn.enable"]);
                ok("off: no Advanced row", fold() === null);
                p.back();
                check("off: its group counts 1", find(rowOf(m => m.id === "module:vpn"), "rowCount")?.text, "1");
                p.field.setText("exit nodes");
                return waitFor(() => p.query === "exit nodes", 3000, "the search");
            },
            () => {
                const p = page();
                check("off: a search finds none of its keys", p.results.length, 0);
                p.field.setText("");
                Settings.setOverride("vpn.enable", true);
                p.openGroup("module:vpn");
                return waitFor(() => keysShown().includes("vpn.sources"), 3000, "the VPN keys");
            },
            () => {
                const p = page();
                check("on: its keys", keysShown(), ["vpn.enable", "vpn.sources", "vpn.rows", "vpn.exitNodes"]);
                ok("hidden: the command keys left out, no Advanced row", fold() === null && p.current.advanced.length === 0);
                Settings.resetOverride("vpn.enable");
                return waitFor(() => keysShown().length === 1, 3000, "VPN off again");
            },
            () => scene("settings/needs-shown"),
            () => {
                check("hidden: shown once vpn.sources holds command", fold()?.rows.map(r => r.key), ["vpn.command.name", "vpn.command.status", "vpn.command.interval", "vpn.command.up", "vpn.command.down", "vpn.command.killSwitch"]);
                check("hidden: under the opened Advanced row", keysShown().slice(-6), ["vpn.command.name", "vpn.command.status", "vpn.command.interval", "vpn.command.up", "vpn.command.down", "vpn.command.killSwitch"]);
            },
            // needs: greyed with what it needs, its control too, no change
            // from the page; once met, as any row (the same delegate)
            () => scene("settings/needs"),
            () => {
                const p = page();
                const row = keyRow("idle.dim");
                t.kept = row;
                check("needs: greyed", row?.muted, true);
                check("needs: what it needs in place of the key", row?.subtitle, "Needs Lock after");
                check("needs: not in the code role", row?.subtitleMono, false);
                const stepper = piece(row, "Stepper");
                check("needs: its control greyed and still", [stepper?.enabled, stepper?.parent.opacity < 1], [false, true]);
                check("needs: Ctrl+Right does nothing", [p.stepRow(row.modelData, 1), Settings.valueAt("idle.dim")], [false, 0]);
                const other = keyRow("idle.monitorsOff");
                check("needs: a row without needs as it is", [other?.muted, other?.subtitle, piece(other, "Stepper")?.enabled], [false, "idle.monitorsOff", true]);
                Settings.setOverride("idle.lock", 600);
                return waitFor(() => !row.muted, 3000, "idle.dim no longer greyed");
            },
            () => {
                const row = keyRow("idle.dim");
                ok("needs: the same row (no rebuild)", row === t.kept);
                check("needs: met, the key path back", [row.subtitle, piece(row, "Stepper").enabled], ["idle.dim", true]);
                Settings.resetOverride("idle.lock");
                // A needs with its own text
                Settings.setOverride("notifications.peek", false);
                page().openGroup("module:notifications");
                return waitFor(() => keyRow("notifications.dnd.allowCritical") !== null, 3000, "the notifications group");
            },
            () => {
                const row = keyRow("notifications.dnd.allowCritical");
                check("needs: its own text", [row.muted, row.subtitle], [true, "Nothing peeks anyway"]);
                Settings.resetOverride("notifications.peek");
            },
            // Units: idle seconds as minutes, fractions as percents; typed
            // and stepped in that unit, written back as the file holds them
            () => scene("settings/lock"),
            () => {
                const p = page();
                const row = keyRow("idle.lock");
                const s = piece(row, "Stepper");
                check("minutes: shown", [s.value, s.unit, s.step, s.min, s.max], [15, "min", 1, 0, 1440]);
                check("minutes: as text", p.valueText(row.modelData), "15 min");
                piece(s, "NumberField").type("20");
                piece(s, "NumberField").accept();
                check("minutes: typed, written in seconds", Settings.valueAt("idle.lock"), 1200);
                check("minutes: Ctrl+Right a minute", [p.stepRow(row.modelData, 1), Settings.valueAt("idle.lock")], [true, 1260]);
                piece(s, "NumberField").type("5000");
                piece(s, "NumberField").accept();
                check("minutes: past the end the limit", [Settings.valueAt("idle.lock"), s.value], [86400, 1440]);
                Settings.resetOverride("idle.lock");
                const dim = piece(keyRow("idle.dimOpacity"), "Stepper");
                check("percent: dim", [dim.value, dim.unit, dim.step, dim.max], [60, "%", 5, 100]);
                return scene("settings/choices");
            },
            () => {
                const p = page();
                const opacity = piece(keyRow("island.opacity"), "Stepper");
                check("percent: opacity", [opacity.value, opacity.unit, opacity.step, opacity.min, opacity.max], [97, "%", 1, 80, 100]);
                opacity.stepBy(1);
                check("percent: + writes the fraction", Settings.valueAt("island.opacity"), 0.98);
                check("percent: as text", p.valueText(keyRow("island.opacity").modelData), "98%");
                Settings.resetOverride("island.opacity");
                const row = keyRow("island.scale");
                t.kept = row;
                const scale = piece(row, "Stepper");
                check("percent: scale", [scale.value, scale.step, scale.min, scale.max], [115, 5, 80, 150]);
                scale.stepBy(-1);
                check("percent: − writes the fraction", Settings.valueAt("island.scale"), 1.1);
                check("percent: Ctrl+Left a step", [p.stepRow(row.modelData, -1), Settings.valueAt("island.scale")], [true, 1.05]);
                ok("rows: a value change keeps the row (a held stepper goes on)", keyRow("island.scale") === t.kept);
                const radius = piece(keyRow("island.radius"), "Stepper");
                check("percent: radius", [radius.value, radius.step, radius.max], [100, 10, 150]);
                Settings.resetOverride("island.scale");
                const delay = piece(keyRow("island.hover.delay"), "Stepper");
                check("ms: as it is, with a space", [delay.value, delay.unit, p.valueText(keyRow("island.hover.delay").modelData)], [120, "ms", "120 ms"]);
            }
        ]
    }

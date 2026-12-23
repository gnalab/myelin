//@ pragma StateDir $BASE/myelin
// The settings engine with modules beside the real ones (probe/: keys of
// every rule kind, a module singleton that reads Settings, and modules that
// break the key rules, each refused with one problem): the schema, the
// defaults, the rules, holdsIn and id lists. test.sh greps the log for the
// warnings too.
import QtQuick
import Quickshell

import qs.modulelist
import qs.modules.probe
import qs.registry
import qs.services
import qs.testlib

ShellRoot {
    id: root

    function same(a: var, b: var): bool {
        return JSON.stringify(a) === JSON.stringify(b);
    }

    Runner {
        id: t

        prefix: "probe: "
        steps: [() => {
                const S = Settings;
                const d = S.defaults;
                const sp = S.schema.problems;
                t.ok("derived enable", d.probe.enable === true && S.values.probe.enable === true, d.probe);
                t.ok("own enable kept", d.probe_off.enable === false, d.probe_off);
                t.ok("derived enable beside other prefixes", d.probe_core.enable === true, d.probe_core);
                t.ok("module defaults merged", d.probe.interval === 30 && d.probe.mode === "fast" && same(d.probe.views, ["launcher"]) && d.bar.probe.dots === 3, d);
                // The modules' bar parts join their zone's default (probe's and
                // probe_core's caption: right, before the core's by order)
                t.ok("core bar untouched", same(d.bar.left, ["workspaces"]) && same(d.bar.center, ["clock"]) && same(d.bar.right, ["probe", "caption", "layout", "tray", "battery"]) && d.tray.max === 6, d.bar);
                // Every module's own roots (its prefixes, bar.<its part>) taken
                // out, the rest is the core's alone; the real modules are here too
                const core = S.build(CoreSettings.keys, []).defaults;
                const stripped = JSON.parse(JSON.stringify(d));
                for (const m of Array.from(Modules.all)) {
                    for (const p of Array.from(m.prefixes))
                        if (!(p in core))
                            delete stripped[p];
                    for (const b of Array.from(m.barParts))
                        if (!(b.name in core.bar))
                            delete stripped.bar[b.name];
                }
                t.ok("defaults minus module keys are the core's", same(stripped, core), Object.keys(stripped).filter(k => !same(stripped[k], core[k])));
                t.ok("rule: min", same(S.problems({
                    probe: {
                        interval: 2
                    }
                }), ["probe.interval should be at least 5, not 2"]), S.problems({
                    probe: {
                        interval: 2
                    }
                }));
                t.ok("rule: oneOf", same(S.problems({
                    probe: {
                        mode: "x"
                    }
                }), ['probe.mode should be one of "fast", "slow", not "x"']), S.problems({
                    probe: {
                        mode: "x"
                    }
                }));
                t.ok("rule: bar part key", same(S.problems({
                    bar: {
                        probe: {
                            dots: 10
                        }
                    }
                }), ["bar.probe.dots should be at most 9, not 10"]), null);
                t.ok("rule: colour", same(S.problems({
                    probe: {
                        colour: "nope"
                    }
                }), ["probe.colour is not a colour: nope"]), S.problems({
                    probe: {
                        colour: "nope"
                    }
                }));
                t.ok("rule: pattern", same(S.problems({
                    probe: {
                        time: "x"
                    }
                }), ['probe.time should look like HH:MM, not "x"']), S.problems({
                    probe: {
                        time: "x"
                    }
                }));
                t.ok("rule: each", same(S.problems({
                    probe: {
                        names: ["a", "abcdef"]
                    }
                }), ["probe.names item 2: too long"]), S.problems({
                    probe: {
                        names: ["a", "abcdef"]
                    }
                }));
                t.ok("rule: whole", same(S.problems({
                    probe: {
                        names: ["a", "b", "c"]
                    }
                }), ["probe.names too many"]), null);
                t.ok("rule: nonEmpty", same(S.problems({
                    probe: {
                        names: []
                    }
                }), ["probe.names should not be empty"]), null);
                t.ok("rule: element", same(S.problems({
                    probe: {
                        numbers: [1, "x"]
                    }
                }), ["probe.numbers should hold only number values, not string"]) && S.problems({
                    probe: {
                        numbers: [1, 2]
                    }
                }).length === 0, S.problems({
                    probe: {
                        numbers: [1, "x"]
                    }
                }));
                t.ok("among with an empty default: strings only", same(S.problems({
                    probe: {
                        watch: [1, "launcher"]
                    }
                }), ["probe.watch should hold only string values, not number"]), S.problems({
                    probe: {
                        watch: [1, "launcher"]
                    }
                }));
                t.ok("among with an empty default: unknown left out", S.problems({
                    probe: {
                        watch: ["launcher", "ghost"]
                    }
                }).length === 0 && S.warnings({
                    probe: {
                        watch: ["launcher", "ghost"]
                    }
                }).length === 1, S.warnings({
                    probe: {
                        watch: ["launcher", "ghost"]
                    }
                }));
                t.ok("module service reads Settings (import cycle)", ProbeService.interval === 30, ProbeService.interval);
                t.ok("rule: enable is boolean", same(S.problems({
                    probe: {
                        enable: "no"
                    }
                }), ["probe.enable should be boolean, not string"]), null);
                t.ok("wrong prefix refused", sp.includes("module probe: key other.x is outside its prefixes (probe) and bar.<its bar part>") && d.other === undefined && same(S.problems({
                    other: {
                        x: 1
                    }
                }), ["unknown key other"]), sp);
                t.ok("core prefix refused", sp.includes("module probe_core: lock belongs to the core settings; its keys under it are left out") && d.lock.extra === undefined && d.probe_core.a === 1, sp);
                t.ok("shared prefix refused", sp.includes("module probe_dup: probe is module probe's too; its keys under it are left out") && d.probe.stolen === undefined && d.probe_dup.b === true, sp);
                t.ok("default outside its rule refused", sp.includes("module probe_core: key probe_core.bad: its default should be at least 1, not 0") && d.probe_core.bad === undefined, sp);
                t.ok("bar part named like a core bar key refused", sp.includes("module probe_core: bar.caption belongs to the core settings; its keys under it are left out") && d.bar.caption === true, sp);
                t.ok("key inside a key refused", sp.includes("module probe_core: key probe_core.a.b is inside key probe_core.a") && d.probe_core.a === 1, sp);
                t.ok("exactly these module problems", sp.length === 6, sp);
                t.ok("no island.states", d.island.states === undefined && same(S.problems({
                    island: {
                        states: ["launcher"]
                    }
                }), ["unknown key island.states"]), d.island);
                t.ok("sets: views and bar parts", same(Object.keys(S.sets), ["views", "barParts"]), Object.keys(S.sets));
                // holdsIn: a layer holds a key while it has a value the key takes
                t.ok("holdsIn: set", S.holdsIn({
                    probe: {
                        interval: 10
                    }
                }, "probe.interval") === true, null);
                t.ok("holdsIn: at its default", S.holdsIn({
                    probe: {
                        interval: 30
                    }
                }, "probe.interval") === true, null);
                t.ok("holdsIn: refused value", S.holdsIn({
                    probe: {
                        interval: 2
                    }
                }, "probe.interval") === false, null);
                t.ok("holdsIn: wrong kind", S.holdsIn({
                    probe: {
                        interval: "x"
                    }
                }, "probe.interval") === false, null);
                t.ok("holdsIn: missing", S.holdsIn({
                    probe: {
                        mode: "slow"
                    }
                }, "probe.interval") === false && S.holdsIn({}, "probe.interval") === false, null);
                t.ok("holdsIn: a parent not an object", S.holdsIn({
                    probe: 5
                }, "probe.interval") === false, null);
                t.ok("holdsIn: unknown names dropped still hold", S.holdsIn({
                    probe: {
                        views: ["ghost"]
                    }
                }, "probe.views") === true, null);
                t.ok("holdsIn: another key's problem", S.holdsIn({
                    probe: {
                        interval: 10,
                        mode: "x"
                    }
                }, "probe.interval") === true, null);

                console.warn("STEP load-rule");
                S.load(JSON.stringify({
                    probe: {
                        interval: 2,
                        enable: false
                    }
                }));
                t.ok("bad value falls back", S.values.probe.interval === 30 && S.values.probe.enable === false, S.values.probe);
                console.warn("STEP load-ids");
                const ids = {
                    probe: {
                        views: ["launcher", "ghost", "power", "ghost"]
                    }
                };
                S.load(JSON.stringify(ids));
                t.ok("module id list keeps the known", same(S.values.probe.views, ["launcher", "power"]), S.values.probe.views);
                t.ok("module id list: one warning per name, no problem", S.problems(ids).length === 0 && S.warnings(ids).length === 1, S.warnings(ids));
                console.warn("STEP load-states");
                S.load(JSON.stringify({
                    island: {
                        states: ["launcher"]
                    }
                }));
                t.ok("island.states is an unknown key: modules stay on", S.values.island.states === undefined && Array.from(Modules.all).every(m => S.moduleOn(m.name) === (S.defaultAt(m.enableKey) === true)), S.values.island);
            }]
    }
}

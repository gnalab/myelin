//@ pragma StateDir $BASE/myelin
// The settings files the engine gets, and what it makes of them: every case
// of cases.json (a user file, maybe a system file) plus cases generated from
// the keys' rules (each rule broken and at its edge), loaded one after
// another into Settings. Per case the log gets "CASE <name>", the
// warnings the merge gives, then "DUMP" and what readers see: problems(),
// warnings(), the values that differ from the defaults, the dock's sections.
// golden.py turns the log into the text test.sh compares with golden.txt.
import QtQuick
import Quickshell
import Quickshell.Io

import qs.registry
import qs.services
import qs.testlib

ShellRoot {
    id: root

    FileView {
        id: casesFile

        path: Quickshell.env("CASES")
        blockLoading: true
    }

    function put(tree: var, key: string, v: var): void {
        const ws = key.split(".");
        for (const w of ws.slice(0, -1))
            tree = tree[w] = tree[w] ?? {};
        tree[ws[ws.length - 1]] = v;
    }

    // The cases the rules give: each rule broken (and at its edges)
    function generated(): var {
        const out = [];
        for (const k of Object.keys(Settings.rules)) {
            const r = Settings.rules[k];
            const d = Settings.defaultAt(k);
            const add = (what, v) => out.push({
                    name: `rule ${k}: ${what}`,
                    user: Settings.nest(k, v)
                });
            const kd = Settings.kind(d);
            if (kd === "number") {
                if (r.min !== undefined) {
                    add("below min", r.min - 1);
                    add("at min", r.min);
                }
                if (r.max !== undefined) {
                    add("above max", r.max + 1);
                    add("at max", r.max);
                }
                if (r.integer)
                    add("fraction", (r.min ?? 0) + 0.5);
            } else if (kd === "string") {
                if (r.oneOf)
                    add("not one of", "x-nope");
                if (r.pattern) {
                    const bad = ["", "relative/x", "~x", "24:00", "a/b"].find(x => !r.pattern.test(x));
                    if (bad !== undefined)
                        add(`not its pattern (${JSON.stringify(bad)})`, bad);
                }
                if (r.color)
                    add("not a colour", "nope");
            } else if (kd === "array") {
                const want = r.element ?? (r.among && !r.field ? "string" : d.length > 0 ? Settings.kind(d[0]) : "");
                if (want !== "")
                    add(`an item not ${want}`, [want === "number" ? "x" : 5]);
                if (r.nonEmpty)
                    add("empty", []);
                if (r.among && !r.field)
                    add("an unknown name", ["ghost"]);
            }
        }
        return out;
    }

    function generatedUser(what: string): var {
        const t = {};
        for (const k of Object.keys(Settings.rules)) {
            const d = Settings.defaultAt(k);
            put(t, k, what === "kinds-bad" ? (Settings.kind(d) === "string" ? 5 : "x") : d);
        }
        return t;
    }

    function runCase(c: var, defaultDock: string): void {
        console.warn("CASE " + c.name);
        const user = c.generate ? generatedUser(c.generate) : c.user;
        console.warn("USER " + JSON.stringify(user));
        if (c.system)
            console.warn("SYSTEM " + JSON.stringify(c.system));
        Settings.systemFiles = c.system ? {
            [Settings.systemPaths[0]]: c.system
        } : {};
        Settings.readUser("{}");
        Settings.readUser(JSON.stringify(user));
        Settings.apply();
        const changed = Object.keys(Settings.rules).filter(k => JSON.stringify(Settings.valueAt(k)) !== JSON.stringify(Settings.defaultAt(k))).map(k => [k, Settings.valueAt(k)]);
        const dock = JSON.stringify(Views.dockSections(Settings.values.dock.sections));
        console.warn("DUMP " + JSON.stringify({
            problems: Settings.problems(user),
            warnings: Settings.warnings(user),
            changed: changed,
            dock: dock === defaultDock ? null : Views.dockSections(Settings.values.dock.sections)
        }));
    }

    Runner {
        id: t

        prefix: "cases: "
        steps: [() => {
                for (const k of Object.keys(Settings.rules))
                    console.warn("DEFAULT " + k + " = " + JSON.stringify(Settings.defaultAt(k)));
                const cases = JSON.parse(casesFile.text()).concat(root.generated());
                const defaultDock = JSON.stringify(Views.dockSections(Settings.values.dock.sections));
                for (const c of cases)
                    root.runCase(c, defaultDock);
                console.warn("CASE (end)");
                t.ok(`${cases.length} cases ran`, true, "");
            }]
    }
}

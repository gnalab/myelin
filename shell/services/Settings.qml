pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import qs.modulelist
import qs.registry

// Runtime settings, reloaded on change. Layers, later ones win: the keys'
// defaults < the system files (myelin/settings.json in each $XDG_CONFIG_DIRS
// folder, else /etc/xdg) < the user's file ($XDG_CONFIG_HOME/myelin/
// settings.json) < the settings page's overrides.json in the state folder
// (ignored while a settings file sets settings.overrides false). Objects merge
// key by key, anything else replaces; a bad value or unknown key is warned
// with its file and the layers below decide. The keys are the core's
// (CoreSettings) and the modules' (ModuleSpec.settings, each under its own
// prefixes), joined by `schema`; every module gets <name>.enable.
Singleton {
    id: root

    // What the bar's zones can hold: every part, a module's also while it is off
    readonly property list<string> barParts: BarParts.names
    readonly property list<string> coreBarParts: BarParts.coreNames

    readonly property var sets: ({
            views: Views.ids,
            barParts: Array.from(barParts)
        })

    // { defaults, rules, fileOnly, entries, problems }: see build()
    readonly property var schema: build(CoreSettings.keys, Modules.all)
    readonly property var defaults: schema.defaults
    readonly property var rules: schema.rules
    // Every key in schema order, for the settings page: { key, module, label,
    // doc, unit, step, integer, advanced, fileOnly, shownAs, needs }
    readonly property var entries: schema.entries
    readonly property var entryOf: {
        const out = {};
        for (const e of entries)
            out[e.key] = e;
        return out;
    }

    // The user's file as parsed (the settings page reads it)
    property var file: ({})
    // Each system file as parsed, by path ({} while missing)
    property var systemFiles: ({})
    // The settings files merged over the defaults (`values` without overrides)
    property var below: merge(defaults, {}, "", [])
    property var values: merge(defaults, {}, "", [])
    // Set after every file's first read: the start merges and warns once
    property bool started: false
    property bool filesDue: false
    // What the layers got wrong, by key path, for the settings page:
    // { path, value, text } for a refused value, { path, names } for names left
    // out of an id list. A higher layer with a good value clears it.
    property var issues: ({})
    property var fileIssues: ({})

    readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/myelin/settings.json"

    // Settings can't import qs.lib: the settings check loads it without lib/
    readonly property string stateDir: Quickshell.stateDir
    readonly property string overridesPath: stateDir + "/overrides.json"
    // Kept also while it is ignored
    property var overrides: ({})
    // Why overrides.json can't be used, or "": while set, its last good parse
    // is kept and nothing writes over it
    property string overridesProblem: ""
    readonly property bool overridesBroken: overridesProblem !== ""
    readonly property bool overridesOn: below.settings.overrides
    // The settings page's read-only notice, or "" when changes are taken
    readonly property string overridesBlocked: !overridesOn ? "Declared in settings.json" : overridesBroken ? "overrides.json " + overridesProblem : ""
    // Why the last write failed, or "" (the change holds until a restart)
    property string saveError: ""
    property bool folderMade: false
    // The texts of overrides.json this shell holds already (read or written):
    // reading one of them is its own save or a stale one and merges nothing
    property var knownTexts: []
    property bool unsaved: false
    // A write is under way: the next one waits (two at once can land out of order)
    property bool saving: false
    property bool watching: false
    signal overridesSaved

    // Lowest priority first: XDG_CONFIG_DIRS lists the most important first.
    // Relative folders are skipped (XDG spec); the user's own file never counts.
    readonly property list<string> systemPaths: {
        const dirs = (Quickshell.env("XDG_CONFIG_DIRS") || "/etc/xdg").split(":");
        const out = [];
        for (const dir of dirs) {
            const p = dir.replace(/\/+$/, "") + "/myelin/settings.json";
            if (dir.startsWith("/") && p !== path && !out.includes(p))
                out.push(p);
        }
        return out.reverse();
    }

    function kind(v: var): string {
        return v === null ? "null" : Array.isArray(v) ? "array" : typeof v;
    }

    // Merges `over` into a copy of `def` (which has every key), so a bad value
    // falls back to `def`'s. Problems go into `found` as { key, text },
    // { key, unknown: true } or { key, name } (a name left out of an id list).
    // Arrays are copied, so nothing can change the defaults through `values`.
    function merge(def: var, over: var, prefix: string, found: var): var {
        for (const k of Object.keys(over)) {
            if (!(k in def))
                found.push({
                    key: prefix + k,
                    unknown: true
                });
        }
        const out = {};
        for (const k of Object.keys(def)) {
            const key = prefix + k;
            const d = def[k];
            const v = over[k];
            const fallback = kind(d) === "object" ? merge(d, {}, key + ".", found) : kind(d) === "array" ? d.slice() : d;
            if (v === undefined) {
                out[k] = fallback;
            } else if (kind(v) !== kind(d)) {
                found.push({
                    key: key,
                    text: `should be ${kind(d)}, not ${kind(v)}`
                });
                out[k] = fallback;
            } else if (kind(d) === "object") {
                out[k] = merge(d, v, key + ".", found);
            } else {
                const r = vet(rules[key] ?? {}, defaultAt(key), v);
                if (r.problem !== "")
                    found.push({
                        key: key,
                        text: r.problem
                    });
                for (const name of r.problem === "" ? r.dropped : [])
                    found.push({
                        key: key,
                        name: name
                    });
                out[k] = r.problem !== "" ? fallback : kind(r.value) === "array" ? r.value.slice() : r.value;
            }
        }
        return out;
    }

    function review(obj: var): var {
        const found = [];
        merge(defaults, obj, "", found);
        return found;
    }

    // One text per problem, [] when none; names left out are warnings(). The Nix
    // build's settings check fails on any.
    function problems(obj: var): var {
        if (kind(obj) !== "object")
            return [`should hold an object, not ${kind(obj)}`];
        return review(obj).filter(p => p.name === undefined).map(p => p.unknown ? `unknown key ${p.key}` : `${p.key} ${p.text}`);
    }

    // Names in the id lists that no view or part has (left out of the list);
    // the Nix build's settings check prints them and passes.
    function warnings(obj: var): var {
        if (kind(obj) !== "object")
            return [];
        return review(obj).filter(p => p.name !== undefined).map(dropText);
    }

    function dropText(p: var): string {
        return `unknown name "${p.name}" in ${p.key}, left out (known: ${sets[rules[p.key].among].join(", ")})`;
    }

    function valueIn(tree: var, key: string): var {
        return key.split(".").reduce((o, w) => kind(o) === "object" ? o[w] : undefined, tree);
    }

    function titleOf(word: string): string {
        return word.charAt(0).toUpperCase() + word.slice(1);
    }

    // A module without a panel is named and placed by its first titled section
    function titledSection(sections: var): var {
        return Array.from(sections).filter(s => s.title !== "").sort((a, b) => a.order - b.order)[0] ?? null;
    }

    function defaultAt(key: string): var {
        return valueIn(defaults, key);
    }

    function valueAt(key: string): var {
        return valueIn(values, key);
    }

    // Key.needs holds (true without one): the key's value is `value`, isn't
    // `not`, or is a list holding `has`
    function needsMet(needs: var): bool {
        if (!needs)
            return true;
        const v = valueAt(needs.key);
        if (needs.has !== undefined)
            return Array.isArray(v) && v.includes(needs.has);
        const same = x => JSON.stringify(v) === JSON.stringify(x);
        return needs.not !== undefined ? !same(needs.not) : same(needs.value);
    }

    function needsText(needs: var): string {
        return needs.text || `Needs ${entryOf[needs.key]?.label ?? needs.key}`;
    }

    // A number as the settings page shows it (Key.shownAs), clear of float noise
    // (1.15 * 100 is 115, not 114.99999999999999); anything else as it is
    function toShown(key: string, v: var): var {
        const a = entryOf[key]?.shownAs;
        return a && typeof v === "number" ? Number((v * a.factor).toPrecision(12)) : v;
    }

    function fromShown(key: string, v: real): real {
        const a = entryOf[key]?.shownAs;
        if (!a)
            return v;
        const out = Number((v / a.factor).toPrecision(12));
        return rules[key]?.integer ? Math.round(out) : out;
    }

    function isOn(key: string): bool {
        return valueAt(key) === true;
    }

    function moduleOn(name: string): bool {
        const m = Array.from(Modules.all).find(x => x.name === name);
        return m !== undefined && isOn(m.enableKey);
    }

    // `v` under `rule`: { value, dropped, problem }. Array items must be of the
    // default's item kind (strings for `among` names); names outside the set are
    // taken out (into `dropped`) before `each`, `whole` and `nonEmpty` look.
    function vet(rule: var, def: var, v: var): var {
        const out = {
            value: v,
            dropped: [],
            problem: ""
        };
        if (kind(v) === "array") {
            const d = def ?? [];
            const want = rule.element ?? (rule.among && !rule.field ? "string" : d.length > 0 ? kind(d[0]) : "");
            const bad = want === "" ? -1 : v.findIndex(x => kind(x) !== want);
            if (bad >= 0) {
                out.problem = `should hold only ${want} values, not ${kind(v[bad])}`;
                return out;
            }
            if (rule.among) {
                const set = sets[rule.among];
                const known = x => {
                    if (typeof x !== "string" || set.includes(x))
                        return true;
                    if (!out.dropped.includes(x))
                        out.dropped.push(x);
                    return false;
                };
                const f = rule.field;
                out.value = !f ? v.filter(known) : v.map(s => kind(s) === "object" && Array.isArray(s[f]) ? Object.assign({}, s, {
                        [f]: s[f].filter(known)
                    }) : s);
            }
            const items = out.value;
            for (let i = 0; rule.each && i < items.length && out.problem === ""; i++) {
                const problem = rule.each(items[i]);
                if (problem !== "")
                    out.problem = `item ${i + 1}: ${problem}`;
            }
            if (out.problem === "" && rule.whole)
                out.problem = rule.whole(items);
            if (out.problem === "" && rule.nonEmpty && items.length === 0)
                out.problem = "should not be empty";
            return out;
        }
        if (rule.oneOf && !rule.oneOf.includes(v))
            out.problem = `should be one of ${rule.oneOf.map(x => `"${x}"`).join(", ")}, not "${v}"`;
        else if (rule.min !== undefined && v < rule.min)
            out.problem = `should be at least ${rule.min}, not ${v}`;
        else if (rule.max !== undefined && v > rule.max)
            out.problem = `should be at most ${rule.max}, not ${v}`;
        else if (rule.integer && !Number.isInteger(v))
            out.problem = `should be a whole number, not ${v}`;
        else if (rule.pattern && !rule.pattern.test(v))
            out.problem = `should look like ${rule.hint}, not "${v}"`;
        else if (rule.color && !isColor(v))
            out.problem = `is not a colour: ${v}`;
        return out;
    }

    function ruleOf(k: var): var {
        const rule = {};
        if ((k.oneOf ?? []).length > 0)
            rule.oneOf = Array.from(k.oneOf);
        for (const f of ["min", "max", "pattern", "each", "whole"]) {
            if (k[f] !== undefined && k[f] !== null)
                rule[f] = k[f];
        }
        for (const f of ["integer", "nonEmpty", "color", "element", "hint", "among", "field"]) {
            if (k[f])
                rule[f] = k[f];
        }
        return rule;
    }

    // The schema: the core's keys, then each module's, checked
    function build(core: var, modules: var): var {
        const defs = {};
        const rules = {};
        const problems = [];
        const fileOnly = [];
        const entries = [];
        let module = "";
        const sayOf = [];
        const owner = {};
        const word = /^[A-Za-z][A-Za-z0-9_]*$/;
        // Adds a key once its default passes its rule and its path is free
        const add = (k, rule, say) => {
            const r = vet(rule, k.value, k.value);
            if (r.problem !== "" || r.dropped.length > 0) {
                say(`key ${k.key}: its default ${r.problem !== "" ? r.problem : "names " + r.dropped.map(x => `"${x}"`).join(", ") + ", not in its set"}`);
                return false;
            }
            const words = k.key.split(".");
            let o = defs;
            for (let i = 0; i < words.length - 1; i++) {
                if (!(words[i] in o))
                    o[words[i]] = {};
                else if (kind(o[words[i]]) !== "object") {
                    say(`key ${k.key} is inside key ${words.slice(0, i + 1).join(".")}`);
                    return false;
                }
                o = o[words[i]];
            }
            const last = words[words.length - 1];
            if (last in o) {
                say(`key ${k.key} is declared twice (or holds other keys)`);
                return false;
            }
            o[last] = kind(k.value) === "array" ? JSON.parse(JSON.stringify(k.value)) : k.value;
            rules[k.key] = rule;
            if (k.fileOnly === true)
                fileOnly.push(k.key);
            entries.push({
                key: k.key,
                module: module,
                label: k.label ?? "",
                doc: k.doc ?? "",
                unit: k.unit ?? "",
                step: k.step ?? 0,
                integer: k.integer === true,
                advanced: k.advanced === true,
                fileOnly: k.fileOnly === true,
                shownAs: k.shownAs ? Object.assign({}, k.shownAs) : null,
                needs: k.needs ? Object.assign({}, k.needs) : null
            });
            sayOf.push(say);
            return true;
        };
        const sayCore = text => problems.push(`core: ${text}`);
        for (const k of Array.from(core))
            add(k, ruleOf(k), sayCore);
        const coreWords = Object.keys(defs);
        const coreBar = Object.keys(defs.bar ?? {});
        for (const m of modules) {
            module = m.name;
            const say = text => problems.push(`module ${m.name}: ${text}`);
            const prefixes = Array.from(m.prefixes);
            const roots = [];
            const refused = [];
            const claim = (root, core) => {
                if (roots.includes(root) || refused.includes(root))
                    return;
                if (core)
                    say(`${root} belongs to the core settings; its keys under it are left out`);
                else if (owner[root] !== undefined)
                    say(`${root} is module ${owner[root]}'s too; its keys under it are left out`);
                else
                    owner[root] = m.name;
                (owner[root] === m.name ? roots : refused).push(root);
            };
            for (const p of prefixes) {
                if (word.test(p))
                    claim(p, coreWords.includes(p));
                else
                    say(`prefix "${p}" is not one word`);
            }
            for (const part of Array.from(m.barParts))
                claim("bar." + part.name, coreBar.includes(part.name) || coreBarParts.includes(part.name));
            const keys = Array.from(m.settings);
            const enable = m.enableKey;
            const own = keys.find(k => k.key === enable);
            if (own && typeof own.value !== "boolean") {
                say(`${enable} should be a boolean`);
                keys.splice(keys.indexOf(own), 1);
            }
            if (!prefixes.includes(m.name))
                say(`its prefixes leave out its name, so it has no ${enable}`);
            else if (!own || typeof own.value !== "boolean") {
                const panel = Array.from(m.panels)[0] ?? titledSection(m.sections);
                keys.unshift({
                    key: enable,
                    value: true,
                    label: panel?.title || titleOf(m.name),
                    doc: `the ${m.name} module; \`false\` turns it off.`
                });
            }
            for (const k of keys) {
                const path = k.key;
                const words = path.split(".");
                const root = words[0] === "bar" && words.length > 2 ? "bar." + words[1] : words[0];
                const rule = ruleOf(k);
                if (words.length < 2 || !words.every(w => word.test(w)))
                    say(`key "${path}" is no key path (words joined by dots)`);
                else if (refused.includes(root))
                    continue;
                else if (!roots.includes(root))
                    say(`key ${path} is outside its prefixes (${prefixes.join(", ")}) and bar.<its bar part>`);
                else if (k.value === undefined || k.value === null)
                    say(`key ${path} has no default (value)`);
                else if (kind(k.value) === "object")
                    say(`key ${path}: a default is a value or a list, not an object`);
                else if (rule.among && !(rule.among in sets))
                    say(`key ${path}: among "${rule.among}" is no set (${Object.keys(sets).join(", ")})`);
                else
                    add(k, rule, say);
            }
        }
        // A bad needs or shownAs is dropped; the key stays
        entries.forEach((e, i) => {
            const n = e.needs;
            if (n) {
                const how = ["value", "not", "has"].filter(f => n[f] !== undefined);
                if (!(n.key in rules)) {
                    sayOf[i](`key ${e.key} needs ${n.key}, which is no key`);
                    e.needs = null;
                } else if (how.length !== 1) {
                    sayOf[i](`key ${e.key}: needs takes one of value, not, has, not ${how.length}`);
                    e.needs = null;
                }
            }
            const a = e.shownAs;
            if (a && !(a.factor > 0 && a.step > 0 && typeof a.unit === "string")) {
                sayOf[i](`key ${e.key}: shownAs needs a unit, a factor and a step above 0`);
                e.shownAs = null;
            }
        });
        return {
            defaults: defs,
            rules: rules,
            fileOnly: fileOnly,
            entries: entries,
            problems: problems
        };
    }

    function isColor(v: string): bool {
        try {
            Qt.color(v);
            return true;
        } catch (e) {
            return false;
        }
    }

    // A file's text as a settings object, or null with a warning. `quiet`: no
    // warning for bad JSON while a change settles (the next read warns)
    function parse(text: string, name: string, quiet: bool): var {
        let parsed;
        try {
            parsed = JSON.parse(text);
        } catch (e) {
            // Also an empty file, which an editor may leave for a moment while saving
            if (!quiet)
                console.warn(`settings: ${name} is not valid JSON (${e.message}); keeping its last good settings`);
            return null;
        }
        if (kind(parsed) !== "object") {
            console.warn(`settings: ${name} should hold an object, not ${kind(parsed)}; keeping its last good settings`);
            return null;
        }
        return parsed;
    }

    // The user's file from `text`, merged at once (the gallery)
    function load(text: string): void {
        if (readUser(text))
            apply();
    }

    // overrides.json from `text`, in memory only (the gallery and the tests)
    function loadOverrides(text: string): void {
        if (readOverrides(text))
            applyOverrides(true);
    }

    function readUser(text: string, quiet: bool): bool {
        const parsed = parse(text, path, quiet);
        if (parsed === null)
            return false;
        file = parsed;
        return true;
    }

    // `text` null: the file is missing
    function readSystem(p: string, text: var, quiet: bool): bool {
        const parsed = text === null ? {} : parse(text, p, quiet);
        if (parsed === null)
            return false;
        const files = Object.assign({}, systemFiles);
        files[p] = parsed;
        systemFiles = files;
        schedule();
        return true;
    }

    function readOverrides(text: string, quiet: bool): bool {
        const parsed = parse(text, overridesPath, quiet);
        if (parsed === null) {
            let problem = "is not valid JSON";
            try {
                JSON.parse(text);
                problem = "doesn't hold a settings object";
            } catch (e) {}
            overridesProblem = problem;
            return false;
        }
        overridesProblem = "";
        overrides = parsed;
        return true;
    }

    // overrides.json as read: merges when it changed. A known text, or a read
    // while a write is under way (the write lands after it and wins), merges
    // nothing. A text that isn't a settings object warns on every read.
    function takeOverrides(text: string, quiet: bool): void {
        if (saving || knownTexts.includes(text))
            return;
        const before = JSON.stringify(overrides);
        if (!readOverrides(text, quiet)) {
            knownTexts = [];
            return;
        }
        knownTexts = [text];
        if (JSON.stringify(overrides) !== before)
            scheduleOverrides();
    }

    // Missing is an empty layer; any other error keeps the last good parse and
    // marks it broken, so nothing writes over a file that wasn't read
    function overridesFailed(error: int): void {
        if (error !== FileViewError.FileNotFound) {
            console.warn(`settings: ${overridesPath} can't be read (${FileViewError.toString(error)}); keeping its last good settings`);
            overridesProblem = error === FileViewError.PermissionDenied ? "can't be read: permission denied" : error === FileViewError.NotAFile ? "is not a file" : `can't be read (${FileViewError.toString(error)})`;
            return;
        }
        overridesProblem = "";
        knownTexts = [];
        if (Object.keys(overrides).length > 0) {
            overrides = {};
            scheduleOverrides();
        }
    }

    // Merges once per event-loop turn, so a reload of every file warns once
    function schedule(): void {
        if (!started)
            return;
        filesDue = true;
        Qt.callLater(applyDue);
    }

    function scheduleOverrides(): void {
        if (started)
            Qt.callLater(applyDue);
    }

    function applyDue(): void {
        if (filesDue)
            apply();
        else
            applyOverrides(true);
    }

    function apply(): void {
        if (!started)
            return;
        filesDue = false;
        let v = merge(defaults, {}, "", []);
        let under = "the default";
        const found = {};
        for (const p of systemPaths) {
            const layer = systemFiles[p] ?? {};
            if (Object.keys(layer).length === 0)
                continue;
            v = mergeLayer(v, layer, p, under, true, found);
            under = "the system settings or the default";
        }
        below = mergeLayer(v, file, path, under, true, found);
        fileIssues = found;
        applyOverrides(true);
    }

    // `warn` false for a change from the page or IPC: it was checked already
    function applyOverrides(warn: bool): void {
        if (!started)
            return;
        let next = below;
        const found = Object.assign({}, fileIssues);
        if (!below.settings.overrides) {
            if (warn && Object.keys(overrides).length > 0)
                console.warn(`settings: settings.overrides is false (in ${sourceOf("settings.overrides")}); ignoring ${overridesPath}`);
        } else {
            const layer = withoutFileOnly(overrides, warn);
            next = mergeLayer(below, layer, overridesPath, "the settings files or the default", warn, found);
        }
        issues = found;
        values = next;
    }

    // The overrides can't set fileOnly keys (they can't turn off the page that
    // writes them)
    function withoutFileOnly(layer: var, warn: bool): var {
        let out = layer;
        for (const key of schema.fileOnly) {
            const words = key.split(".");
            const last = words.pop();
            if (out === layer)
                out = JSON.parse(JSON.stringify(layer));
            const parent = valueIn(out, words.join("."));
            if (kind(parent) !== "object" || !(last in parent))
                continue;
            if (warn)
                console.warn(`settings: ${key} is read from the settings files only; ignored (in ${overridesPath})`);
            delete parent[last];
        }
        return out;
    }

    // Merges `layer` (the file `name`) over `base`; its problems replace a lower
    // layer's in `into`, a good value clears them
    function mergeLayer(base: var, layer: var, name: string, below: string, warn: bool, into: var): var {
        const found = [];
        const out = merge(base, layer, "", found);
        const bad = found.map(p => p.key);
        for (const key of keysIn(layer, "")) {
            if (key in rules && !bad.includes(key))
                delete into[key];
        }
        for (const p of found) {
            if (warn)
                console.warn(p.name !== undefined ? `settings: ${dropText(p)} (in ${name})` : p.unknown ? `settings: unknown key ${p.key}, ignored (in ${name})` : `settings: ${p.key} ${p.text}; using ${below} (in ${name})`);
            if (p.unknown)
                continue;
            if (p.name === undefined)
                into[p.key] = {
                    path: name,
                    value: valueIn(layer, p.key),
                    text: p.text
                };
            else if (into[p.key]?.names && into[p.key].path === name)
                into[p.key].names.push(p.name);
            else
                into[p.key] = {
                    path: name,
                    names: [p.name]
                };
        }
        return out;
    }

    function keysIn(tree: var, prefix: string): var {
        let out = [];
        for (const k of Object.keys(tree)) {
            const v = tree[k];
            out = kind(v) === "object" ? out.concat(keysIn(v, prefix + k + ".")) : out.concat([prefix + k]);
        }
        return out;
    }

    function isOverridden(key: string): bool {
        return below.settings.overrides && !schema.fileOnly.includes(key) && holdsIn(overrides, key);
    }

    // The most important system file that sets `key`, or ""
    function systemOf(key: string): string {
        const paths = Array.from(systemPaths);
        for (let i = paths.length - 1; i >= 0; i--) {
            if (holdsIn(systemFiles[paths[i]] ?? {}, key))
                return paths[i];
        }
        return "";
    }

    // "override", "user", "system" or "default"
    function layerOf(key: string): string {
        if (isOverridden(key))
            return "override";
        if (holdsIn(file, key))
            return "user";
        return systemOf(key) !== "" ? "system" : "default";
    }

    function sourceOf(key: string): string {
        switch (layerOf(key)) {
        case "override":
            return overridesPath;
        case "user":
            return path;
        case "system":
            return systemOf(key);
        }
        return "the default";
    }

    // `layer` sets `key` to a value it takes (a refused one counts as unset)
    function holdsIn(layer: var, key: string): bool {
        const x = valueIn(layer, key);
        return x !== undefined && !review(nest(key, x)).some(p => p.key === key && p.text !== undefined);
    }

    // A watched settings file, read again 300 ms after the last change:
    // Quickshell 0.3.2's FileView drops a change that lands during a read, so an
    // in-place save can leave a half-written read with no further event.
    component SettingsFile: FileView {
        id: settingsFile

        readonly property bool settling: recheck.running
        property bool rechecking: false
        // Its text or error code
        property var taken: undefined
        property Timer recheck: Timer {
            interval: 300
            onTriggered: {
                settingsFile.rechecking = true;
                settingsFile.reload();
            }
        }

        // False when the second read finds what the last one took
        function news(read: var): bool {
            const again = rechecking && read === taken;
            rechecking = false;
            return !again;
        }

        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: {
            rechecking = false;
            reload();
            recheck.restart();
        }
    }

    SettingsFile {
        id: view

        path: root.path
        // The first read blocks, so the first frame has the file's values
        onLoaded: {
            const t = text();
            if (news(t) && root.readUser(t, settling)) {
                taken = t;
                root.schedule();
            }
        }
        onLoadFailed: error => {
            if (!news(error))
                return;
            taken = error;
            root.file = {};
            root.schedule();
        }
    }

    Variants {
        id: systemViews

        model: root.systemPaths

        SettingsFile {
            required property string modelData

            path: modelData
            onLoaded: {
                const t = text();
                if (news(t) && root.readSystem(modelData, t, settling))
                    taken = t;
            }
            onLoadFailed: error => {
                if (news(error) && root.readSystem(modelData, null, false))
                    taken = error;
            }
        }
    }

    SettingsFile {
        id: overridesView

        path: root.overridesPath
        onLoaded: {
            rechecking = false;
            root.takeOverrides(text(), settling);
        }
        onLoadFailed: error => {
            if (!news(error))
                return;
            taken = error;
            root.overridesFailed(error);
        }
        onSaved: {
            root.saving = false;
            root.saveError = "";
            // A file missing at the start isn't watched: watch it now
            if (!root.watching) {
                root.watching = true;
                reload();
            }
            root.flush();
            root.overridesSaved();
        }
        onSaveFailed: error => {
            root.saving = false;
            root.saveError = `${root.overridesPath}: ${FileViewError.toString(error)}`;
            console.warn(`settings: can't write ${root.saveError}; the change holds until the shell restarts`);
        }
    }

    // Why the page or IPC can't set `key` to `value`, or ""
    function refusal(key: string, value: var): string {
        if (!(key in rules))
            return `unknown key ${key}`;
        if (schema.fileOnly.includes(key))
            return `${key} is read from the settings files only`;
        const k = kind(defaultAt(key));
        if (k === "array" || k === "object")
            return `${key} is a list: edit it in the settings file`;
        if (overridesBroken)
            return brokenText();
        if (!below.settings.overrides)
            return `settings.overrides is false (in ${sourceOf("settings.overrides")}): the settings are read-only`;
        const p = review(nest(key, value)).find(x => x.key === key && x.text !== undefined);
        return p === undefined ? "" : `${key} ${p.text}`;
    }

    function brokenText(): string {
        return `${overridesPath} ${overridesProblem}: fix or delete it`;
    }

    function nest(key: string, value: var): var {
        return key.split(".").reduceRight((o, w) => ({
                    [w]: o
                }), value);
    }

    // `tree` with `key` set, or taken out (undefined) with the objects it leaves
    // empty
    function edited(tree: var, key: string, value: var): var {
        const out = JSON.parse(JSON.stringify(tree));
        const words = key.split(".");
        const chain = [out];
        for (const w of words.slice(0, -1)) {
            const o = chain[chain.length - 1];
            if (kind(o[w]) !== "object") {
                if (value === undefined)
                    return out;
                o[w] = {};
            }
            chain.push(o[w]);
        }
        const last = words[words.length - 1];
        if (value !== undefined) {
            chain[chain.length - 1][last] = value;
            return out;
        }
        delete chain[chain.length - 1][last];
        for (let i = chain.length - 1; i > 0 && Object.keys(chain[i]).length === 0; i--)
            delete chain[i - 1][words[i - 1]];
        return out;
    }

    // "" or why not. A value equal to the files' takes the key out, so the file
    // holds only what differs. Applies at once, written soon (`flush`).
    function setOverride(key: string, value: var): string {
        const why = refusal(key, value);
        if (why !== "")
            return why;
        const same = JSON.stringify(valueIn(below, key)) === JSON.stringify(value);
        commit(edited(overrides, key, same ? undefined : value));
        return "";
    }

    function resetOverride(key: string): string {
        if (overridesBroken)
            return brokenText();
        commit(edited(overrides, key, undefined));
        return "";
    }

    function resetAll(): string {
        if (overridesBroken)
            return brokenText();
        commit({});
        return "";
    }

    function commit(next: var): void {
        if (JSON.stringify(next) === JSON.stringify(overrides))
            return;
        overrides = next;
        unsaved = true;
        applyOverrides(false);
        saveTimer.restart();
    }

    // Writes overrides.json if it changed (the page calls it on close)
    function flush(): void {
        saveTimer.stop();
        if (!unsaved || overridesBroken || saving)
            return;
        if (!folderMade) {
            mkdir.running = true;
            return;
        }
        const text = JSON.stringify(overrides, null, 2) + "\n";
        unsaved = false;
        // FileView signals nothing for the text it holds already: saving would
        // never end
        if (text === overridesView.text())
            return;
        saving = true;
        knownTexts = knownTexts.concat([text]).slice(-16);
        overridesView.setText(text);
    }

    // The value as JSON, or as it is for a text key. A missing IPC argument
    // arrives as "undefined" and is refused.
    function setFromText(key: string, text: string): string {
        const why = refusal(key, defaultAt(key));
        if (why !== "")
            return why;
        if (text === "undefined" || text === "")
            return `no value for ${key}`;
        let v;
        try {
            v = JSON.parse(text);
        } catch (e) {
            if (kind(defaultAt(key)) !== "string")
                return `not JSON: ${text}`;
            v = text;
        }
        if (kind(defaultAt(key)) === "string" && kind(v) !== "string")
            v = text;
        return setOverride(key, v);
    }

    Timer {
        id: saveTimer

        interval: 300
        onTriggered: root.flush()
    }

    // The state folder is made private (0700) before the first write;
    // Quickshell and FileView would make it with the umask's mode
    Process {
        id: mkdir

        command: ["sh", "-c", 'umask 077; mkdir -p "$1" && chmod 700 "$1"', "sh", root.stateDir]
        onExited: code => {
            if (code !== 0) {
                root.saveError = `can't make ${root.stateDir}`;
                console.warn(`settings: ${root.saveError}; the change holds until the shell restarts`);
                return;
            }
            root.folderMade = true;
            root.flush();
        }
    }

    function readAll(): void {
        for (const p of schema.problems)
            console.warn(`settings: ${p}`);
        view.text();
        for (const v of systemViews.instances)
            v.text();
        overridesView.text();
        started = true;
        apply();
        const shadowed = keysIn(overrides, "").filter(k => isOverridden(k) && (holdsIn(file, k) || systemOf(k) !== ""));
        if (shadowed.length > 0)
            console.info(`settings: ${overridesPath} sets ${shadowed.join(", ")}, which win over the settings files`);
    }

    Component.onCompleted: readAll()

    function reloadAll(): void {
        view.reload();
        for (const v of systemViews.instances)
            v.reload();
        overridesView.reload();
    }

    // myelin ipc call settings <fn>
    IpcHandler {
        target: "settings"

        // Also for what the file watch misses (a replaced symlink, a new folder);
        // the Nix modules call it after a switch
        function reload(): void {
            root.reloadAll();
        }
        function get(key: string): string {
            if (!(key in root.rules))
                return `unknown key ${key}`;
            return JSON.stringify(root.valueAt(key)) + "\t" + root.layerOf(key);
        }
        // "" or why not, as the settings page
        function set(key: string, value: string): string {
            return root.setFromText(key, value);
        }
        function reset(key: string): string {
            return root.resetOverride(key);
        }
        function resetAll(): string {
            return root.resetAll();
        }
        // One key, a tab and its JSON per line
        function changes(): string {
            return root.keysIn(root.overrides, "").map(k => k + "\t" + JSON.stringify(root.valueIn(root.overrides, k))).join("\n");
        }
    }
}

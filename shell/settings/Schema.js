.pragma library

// The settings schema: build() makes the defaults, rules and entries from the core keys and the modules',
// merge() lays one settings tree over another and vet() checks one value against its rule. Settings passes
// in what they read (its rules, sets, defaults and core bar parts).

function kind(v) {
    return v === null ? "null" : Array.isArray(v) ? "array" : typeof v;
}

// Merges `over` into a copy of `def` (every key), so a bad value falls back to `def`'s. Problems into
// `found`: { key, text }, { key, unknown: true } or { key, name }. Arrays are copied: `values` can't
// change the defaults.
function merge(def, over, prefix, found, rules, sets, defaults) {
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
        const fallback = kind(d) === "object" ? merge(d, {}, key + ".", found, rules, sets, defaults) : kind(d) === "array" ? d.slice() : d;
        if (v === undefined) {
            out[k] = fallback;
        } else if (kind(v) !== kind(d)) {
            found.push({
                key: key,
                text: `should be ${kind(d)}, not ${kind(v)}`
            });
            out[k] = fallback;
        } else if (kind(d) === "object") {
            out[k] = merge(d, v, key + ".", found, rules, sets, defaults);
        } else {
            const r = vet(rules[key] ?? {}, valueIn(defaults, key), v, sets);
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

function valueIn(tree, key) {
    return key.split(".").reduce((o, w) => kind(o) === "object" ? o[w] : undefined, tree);
}

function titleOf(word) {
    return word.charAt(0).toUpperCase() + word.slice(1);
}

// A module without a panel is named and placed by its first titled section
function titledSection(sections) {
    return Array.from(sections).filter(s => s.title !== "").sort((a, b) => a.order - b.order)[0] ?? null;
}

// { value, dropped, problem }. Array items must be of the default's item kind; names outside the set
// go into `dropped` before `each`, `whole` and `nonEmpty` look.
function vet(rule, def, v, sets) {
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

function ruleOf(k) {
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

function build(core, modules, sets, coreBarParts) {
    const defs = {};
    const rules = {};
    const problems = [];
    const fileOnly = [];
    const entries = [];
    let module = "";
    const sayOf = [];
    const owner = {};
    const word = /^[A-Za-z][A-Za-z0-9_]*$/;
    // Once its default passes its rule and its path is free
    const add = (k, rule, say) => {
        const r = vet(rule, k.value, k.value, sets);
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

function isColor(v) {
    try {
        Qt.color(v);
        return true;
    } catch (e) {
        return false;
    }
}

pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.generated

// The views the island can open, in one list: IslandState takes its modes and
// what turns each on from it, the dock its icons, the IPC (`island open`,
// `island views`) its names, Settings the names dock.sections takes, and
// IslandBody checks that each entry has a view. The core's views are listed
// here (`core`); each module's panels (ModuleSpec.panels, through
// generated/Modules.qml) join them, on with their module (<module>.enable).
// A shared panel (`shared: true` in `core`) has no view of the core's: the
// modules bring its content as sections (ModuleSpec.sections), and it is on
// while any of them is.
// Imports only QtQuick, Quickshell and the generated module list: Settings
// imports this file, and the Nix build's settings check
// (nix/settings-check.nix) runs Settings with only the registry (registry/,
// generated/Modules.qml, the modules' manifests) beside it.
Singleton {
    id: root

    // The core's views (the settings page; every other panel is a
    // module's). id: the name for `island open` and dock.sections; title:
    // the name the user sees; icon: the name of the Icons property the dock
    // shows (a view's dockLive may show another, e.g. a muted speaker);
    // group: one of `groups`, or "" for a view that is in no default section
    // (a user can still put it in dock.sections); order: its place in its
    // group, lowest first; enable: the boolean key that turns the view on,
    // or "" for always on. (A module's panel has its module's key there,
    // <module>.enable: `build`.) shared: true for a panel the modules fill
    // with sections, in place of enable: `build` gives it the enable keys of
    // the modules with a section for it (enableAny) and leaves it out while
    // none has one.
    // Plain JS arrays (var), not list<string>: Settings takes `ids` as the
    // set of names of an `among` rule, and its check wants arrays.
    readonly property var core: [
        {
            id: "settings",
            title: "Settings",
            icon: "settings",
            group: "system",
            order: 15,
            enable: "settings.enable"
        },
        {
            id: "look",
            title: "Look",
            icon: "monitor",
            group: "look",
            order: 0,
            shared: true
        }
    ]

    // The groups in the dock's default order; each is one section of the
    // dock, with a divider between them
    readonly property var groups: ["find", "connect", "listen", "look", "system"]

    // The core's views and the modules' panels, in the dock's default order:
    // by group (in the order of `groups`, group "" last), then `order`, then
    // as listed (the core first, the modules in folder order). An entry that
    // can't be one (`problems`) is left out.
    readonly property var all: built.all
    // What is wrong with a module's panel or section, one text each (printed
    // once at start)
    readonly property var problems: built.problems
    readonly property var built: build(Modules.all)

    // The entries from the core's views and the modules' manifests: { all,
    // problems }. A module's panel becomes { id, title, icon, group, order,
    // enable: "<module>.enable", module }. Left out: a panel whose id is
    // taken (a core view's, a mode's, an earlier panel's), whose group is
    // none of `groups` (nor ""), or without a title or an icon. A shared
    // panel gets enableAny (the enable keys of the modules with a section
    // for it) and sections ({ module, enable, order, title, icon } each, by order:
    // the settings page names and places a module without a panel by
    // them); one no module has a section for is left out. A section for a
    // panel that is no shared one is left out.
    function build(modules: var): var {
        const problems = [];
        const entries = [];
        const taken = fixed.slice();
        const shared = core.filter(v => v.shared === true).map(v => v.id);
        const sectionsOf = {};
        for (const m of Array.from(modules)) {
            for (const s of Array.from(m.sections)) {
                if (!shared.includes(s.panel)) {
                    problems.push(`module ${m.name}: a section for ${s.panel}, which is no shared panel; left out`);
                    continue;
                }
                if (!(s.panel in sectionsOf))
                    sectionsOf[s.panel] = [];
                sectionsOf[s.panel].push({
                    module: m.name,
                    enable: m.enableKey,
                    order: s.order,
                    title: s.title,
                    icon: s.icon
                });
            }
        }
        for (const v of core) {
            taken.push(v.id);
            if (v.shared !== true) {
                entries.push(v);
                continue;
            }
            const sections = sectionsOf[v.id] ?? [];
            if (sections.length === 0)
                continue;
            sections.sort((a, b) => a.order - b.order);
            entries.push(Object.assign({}, v, {
                enableAny: Array.from(new Set(sections.map(s => s.enable))),
                sections: sections
            }));
        }
        for (const m of Array.from(modules)) {
            for (const p of Array.from(m.panels)) {
                const say = text => problems.push(`module ${m.name}: panel ${p.name}: ${text}; left out`);
                if (taken.includes(p.name))
                    say(`${p.name} is already a view or mode`);
                else if (p.group !== "" && !groups.includes(p.group))
                    say(`group "${p.group}" is none of ${groups.join(", ")} (nor "")`);
                else if (p.title === "")
                    say("no title");
                else if (p.icon === "")
                    say("no icon");
                else {
                    taken.push(p.name);
                    entries.push({
                        id: p.name,
                        title: p.title,
                        icon: p.icon,
                        group: p.group,
                        order: p.order,
                        enable: m.enableKey,
                        module: m.name
                    });
                }
            }
        }
        // Array.prototype.sort isn't stable here: the place in the list
        // breaks ties
        const rank = v => v.group === "" ? groups.length : groups.indexOf(v.group);
        const keyed = entries.map((v, i) => ({
                    v: v,
                    g: rank(v),
                    i: i
                }));
        keyed.sort((a, b) => a.g - b.g || a.v.order - b.v.order || a.i - b.i);
        return {
            all: keyed.map(k => k.v),
            problems: problems
        };
    }

    Component.onCompleted: Qt.callLater(() => {
        for (const p of root.problems)
            console.warn(`island: ${p}`);
    })

    // The dock's default sections (dock.sections, the same form): each group
    // with its views in the order of `all`
    readonly property var sections: groups.map(g => ({
                name: g,
                items: all.filter(v => v.group === g).map(v => v.id)
            }))

    // The dock's sections as the dock shows them: `chosen` (dock.sections)
    // when it names any, else the default ones
    function dockSections(chosen: var): var {
        return chosen.length > 0 ? chosen : sections;
    }

    // Modes that are always on and are no panel: the rest notch, a peek, the bar
    readonly property var fixed: ["rest", "peek", "bar"]
    // The panels' ids, in order
    readonly property var ids: all.map(v => v.id)
    // Every mode IslandState knows
    readonly property var modes: fixed.concat(ids)

    // The entry of a panel id, or null
    function byId(id: string): var {
        return all.find(v => v.id === id) ?? null;
    }
}

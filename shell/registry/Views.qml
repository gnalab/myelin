pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.modulelist

// The views the island can open: modes for IslandState, icons for the dock, names for IPC and
// dock.sections. Modules' panels join the core's, on with their module; a shared panel has no core view and
// is on while any of its sections is. Imports only QtQuick, Quickshell and the module list: Settings imports
// this folder, also in the Nix settings check.
Singleton {
    id: root

    // The core's views, fields as PanelSpec's; `enable` the key that turns it on ("": always), or `shared`.
    // Plain JS arrays, not list<string>: Settings' `among` check wants arrays.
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
        },
        {
            id: "theme",
            title: "Theme",
            icon: "palette",
            group: "look",
            order: 1,
            enable: ""
        }
    ]

    // The dock's default sections, in order
    readonly property var groups: ["find", "connect", "listen", "look", "system"]

    // Core views and module panels in dock order: by group ("" last), `order`, then as listed
    readonly property var all: built.all
    // Warnings printed once at start
    readonly property var problems: built.problems
    readonly property var built: build(Modules.all)

    // { all, problems }. Left out: a panel with a taken id, an unknown group or no title or icon; a shared
    // panel no module fills; a section for a panel that isn't shared. A shared panel gets enableAny and its
    // `sections` ({ module, enable, order, title, icon }) by order.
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
        // Array.prototype.sort isn't stable here: list position breaks ties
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

    readonly property var sections: groups.map(g => ({
                name: g,
                items: all.filter(v => v.group === g).map(v => v.id)
            }))

    // dock.sections when it names any, else the default
    function dockSections(chosen: var): var {
        return chosen.length > 0 ? chosen : sections;
    }

    // Modes that are always on and are no panel: the rest notch, a peek, the bar
    readonly property var fixed: ["rest", "peek", "bar"]
    readonly property var ids: all.map(v => v.id)
    readonly property var modes: fixed.concat(ids)

    function byId(id: string): var {
        return all.find(v => v.id === id) ?? null;
    }
}

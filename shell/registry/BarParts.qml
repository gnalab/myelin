pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.modulelist

// The bar's parts: the core's (`core`, drawn by BarView) and each module's (ModuleSpec.barParts, drawn by
// modulelist/PartViews.qml while the module is on). They give bar.* their names and defaults.
// Imports only QtQuick, Quickshell and the module list: Settings imports this folder, also in the Nix
// build's settings check.
Singleton {
    id: root

    readonly property list<BarPartSpec> core: [
        BarPartSpec {
            name: "workspaces"
            zone: "left"
            order: 10
        },
        BarPartSpec {
            name: "clock"
            zone: "center"
            order: 10
        },
        BarPartSpec {
            name: "layout"
            zone: "right"
            order: 10
        },
        BarPartSpec {
            name: "battery"
            zone: "right"
            order: 30
            status: true
        }
    ]

    // The core's parts, then the modules' in folder order
    readonly property var all: Array.from(Modules.all).reduce((specs, m) => specs.concat(Array.from(m.barParts)), Array.from(core))
    readonly property var names: all.map(p => p.name)
    readonly property var coreNames: Array.from(core).map(p => p.name)

    // The one part that folds ("": none); only the first that asks does
    readonly property string folding: all.find(p => p.folds)?.name ?? ""

    // Warnings printed once at start
    readonly property var problems: {
        const out = [];
        const folders = all.filter(p => p.folds);
        for (const p of folders.slice(1))
            out.push(`bar part ${p.name} folds too, but only ${folders[0].name} folds`);
        const backdrops = all.filter(p => p.zone === "backdrop");
        for (const p of backdrops.slice(1))
            out.push(`bar part ${p.name} is a backdrop too, but only ${backdrops[0].name} is one`);
        return out;
    }

    Component.onCompleted: Qt.callLater(() => {
        for (const p of root.problems)
            console.warn(`island: ${p}`);
    })

    function isStatus(name: string): bool {
        return all.some(p => p.name === name && p.status);
    }

    // A zone key's default: the zone's part names by `order`, then as listed. A plain JS array, as
    // Settings' type check wants.
    function zoneDefault(zone: string): var {
        // Array.prototype.sort isn't stable here: list position breaks ties
        const keyed = all.map((p, i) => ({
                    p: p,
                    i: i
                })).filter(k => k.p.zone === zone);
        keyed.sort((a, b) => a.p.order - b.p.order || a.i - b.i);
        return keyed.map(k => k.p.name);
    }
}

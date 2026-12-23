pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.modulelist

// Every PeekSpec: the core's (`core`) and each module's (ModuleSpec.peeks).
// Imports only QtQuick, Quickshell and the module list: Settings imports this folder, also in the Nix
// build's settings check.
Singleton {
    id: root

    readonly property list<PeekSpec> core: [
        // The keyboard layout switched: { name }
        PeekSpec {
            kind: "layout"
            shape: "status"
            rank: "status"
            opens: ""
            fullscreen: "status"
            present: d => ({
                        icon: "languages",
                        text: "Keyboard layout",
                        textFit: "label",
                        value: d.name ?? ""
                    })
        },
        // The idle dim is up: { seconds } to the lock stage
        PeekSpec {
            kind: "idle"
            shape: "status"
            rank: "status"
            opens: ""
            fullscreen: "status"
            present: d => ({
                        icon: "lock",
                        text: `Locking in ${d.seconds ?? 0} s`,
                        value: ""
                    })
        }
    ]

    // The core's kinds, then the modules' in folder order
    readonly property var all: Array.from(Modules.all).reduce((specs, m) => specs.concat(Array.from(m.peeks)), Array.from(core))

    // The spec of a kind, or null (the first one declared wins)
    function byKind(kind: string): PeekSpec {
        return all.find(p => p.kind === kind) ?? null;
    }

    // PeekSpec.present of the kind on `data`; {} without one
    function look(kind: string, data: var): var {
        const spec = byKind(kind);
        const present = spec ? spec.present : null;
        return typeof present === "function" ? present(data ?? {}) : {};
    }
}

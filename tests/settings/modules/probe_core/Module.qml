import QtQuick
import qs.registry

ModuleSpec {
    name: "probe_core"
    prefixes: ["probe_core", "lock"]
    settings: [
        Key {
            key: "lock.extra"
            value: 1
        },
        Key {
            key: "probe_core.a"
            value: 1
        },
        Key {
            key: "probe_core.bad"
            value: 0
            min: 1
        },
        Key {
            key: "probe_core.a.b"
            value: 1
        },
        Key {
            key: "bar.caption.size"
            value: 1
        }
    ]
    // A bar part named like a core bar key that is no bar part
    barParts: BarPartSpec {
        name: "caption"
        zone: "right"
    }
}

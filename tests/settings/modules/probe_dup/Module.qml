import QtQuick
import qs.registry

ModuleSpec {
    name: "probe_dup"
    prefixes: ["probe_dup", "probe"]
    settings: [
        Key {
            key: "probe.stolen"
            value: 1
        },
        Key {
            key: "probe_dup.b"
            value: true
        }
    ]
}

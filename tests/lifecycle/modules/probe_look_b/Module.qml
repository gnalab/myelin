// A probe module with a pinned section of the shared panel look, order 10 (the lead while it is on), in
// the Repeater after probe_look_a's, and no panel; probe_look_b.pinned false leaves it in the body
import QtQuick
import qs.registry

ModuleSpec {
    name: "probe_look_b"
    settings: [
        Key {
            key: "probe_look_b.pinned"
            value: true
            label: "Pinned"
            doc: "the probe section is pinned as the lead."
        }
    ]
    sections: SectionSpec {
        panel: "look"
        order: 10
    }
}

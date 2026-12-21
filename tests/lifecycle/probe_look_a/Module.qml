// A probe module with a section of the shared panel look, order 20 (after
// probe_look_b's though its folder comes first) and no panel; its
// probe_look_a.present takes it out of the panel, probe_look_a.tall makes
// it taller than the panel's maximum
import QtQuick
import qs.registry

ModuleSpec {
    name: "probe_look_a"
    settings: [
        Key {
            key: "probe_look_a.present"
            value: true
            label: "Present"
            doc: "the probe section shows."
        },
        Key {
            key: "probe_look_a.tall"
            value: false
            label: "Tall"
            doc: "the probe section is taller than any panel."
        }
    ]
    sections: SectionSpec {
        panel: "look"
        order: 20
        view: Qt.resolvedUrl("ProbeLookA.qml")
        title: "Probe A"
        icon: "server"
    }
}

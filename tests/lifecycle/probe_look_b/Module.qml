// A probe module with a pinned section of the shared panel look, order 10
// (the lead while it is on) and no panel
import QtQuick
import qs.registry

ModuleSpec {
    name: "probe_look_b"
    sections: SectionSpec {
        panel: "look"
        order: 10
        view: Qt.resolvedUrl("ProbeLookB.qml")
    }
}

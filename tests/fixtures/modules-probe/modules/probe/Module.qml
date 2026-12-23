// A module laid into the core alone for the flake check modules-probe: a panel in group connect (empty
// in the core alone), a bar part (last in the right zone by default), a key and a Main.qml IPC target.
import QtQuick

import qs.registry

ModuleSpec {
    name: "probe"
    settings: [
        Key {
            key: "probe.answer"
            value: "pong"
            doc: "What `probe ping` answers."
        }
    ]
    panels: [
        PanelSpec {
            name: "probe"
            title: "Probe"
            icon: "inbox"
            group: "connect"
            order: 25
        }
    ]
    barParts: [
        BarPartSpec {
            name: "probe"
            zone: "right"
            order: 40
        }
    ]
}

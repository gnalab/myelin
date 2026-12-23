// A probe module: a runtime Scope (Main.qml) and one panel in group "connect"
import QtQuick
import qs.registry

ModuleSpec {
    name: "probe"
    panels: PanelSpec {
        name: "probe"
        title: "Probe"
        icon: "server"
        group: "connect"
        order: 15
    }
}

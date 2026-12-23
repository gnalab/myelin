import QtQuick
import qs.registry

ModuleSpec {
    name: "probe_off"
    settings: Key {
        key: "probe_off.enable"
        value: false
        label: "Off"
        doc: "Off by default."
    }
}

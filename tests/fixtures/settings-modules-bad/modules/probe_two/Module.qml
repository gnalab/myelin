// Shares a prefix with probe and leaves out its own name (settings-modules-bad)
import QtQuick
import qs.registry

ModuleSpec {
    name: "probe_two"
    prefixes: ["probe"]
}

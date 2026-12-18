// A module whose prefixes leave out its name: it has no probe_noen.enable, so
// its Main.qml must never load
import qs.registry

ModuleSpec {
    name: "probe_noen"
    prefixes: ["noen"]
}

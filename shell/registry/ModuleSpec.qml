pragma ComponentBehavior: Bound

import QtQuick

// A module's manifest: shell/modules/<name>/Module.qml is one ModuleSpec. It
// declares what the module brings (its settings, panels, sections of shared
// panels, bar parts, peek kinds and the tools it runs); the framework derives
// the rest. modulelist/Modules.qml lists every manifest. A Module.qml imports
// only QtQuick, Quickshell and qs.registry, so the settings check can load
// the manifests without the module's services. Its runtime Scope is no
// declaration but a file beside the manifest, Main.qml (IPC handlers,
// Connections, its own windows), which the shell creates while the module is
// on (modulelist/Mains.qml).
QtObject {
    // The module's id: its folder's name ([a-z][a-z0-9_]*)
    required property string name
    // The key that turns it on (Settings derives it unless the module declares
    // it; none when its prefixes leave out its name)
    readonly property string enableKey: name + ".enable"
    // The first words of the settings keys it owns (e.g. ["network", "bluetooth"]);
    // no two modules share one
    property list<string> prefixes: [name]
    // Entries of the dependency table (packaging/deps.json, by id) its
    // features run or load
    property list<string> deps: []
    // Its settings keys, each with its default, rule and docs
    property list<Key> settings
    // Its panels (island views)
    property list<PanelSpec> panels
    // Its sections of shared panels (a panel the core declares that modules
    // fill, registry/Views.qml)
    property list<SectionSpec> sections
    // Its parts of the bar
    property list<BarPartSpec> barParts
    // Its peek kinds
    property list<PeekSpec> peeks
}

pragma ComponentBehavior: Bound

import QtQuick

// A module's manifest (shell/modules/<name>/Module.qml): its settings, panels, shared-panel sections, bar
// parts and peek kinds. A Module.qml imports only QtQuick, Quickshell and qs.registry, so the settings
// check loads manifests without the module's services. Its runtime Scope is Main.qml beside it, created
// while the module is on (modulelist/Mains.qml).
QtObject {
    // Its folder's name ([a-z][a-z0-9_]*)
    required property string name
    // Its on key; Settings derives it unless declared (none when the prefixes leave out its name)
    readonly property string enableKey: name + ".enable"
    // First words of the keys it owns; no two modules share one
    property list<string> prefixes: [name]
    property list<Key> settings
    property list<PanelSpec> panels
    property list<SectionSpec> sections
    property list<BarPartSpec> barParts
    property list<PeekSpec> peeks
}

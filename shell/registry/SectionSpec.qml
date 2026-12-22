pragma ComponentBehavior: Bound

import QtQuick

// A section a module adds to a shared panel: a panel the core declares once
// (registry/Views.qml, `shared: true`) whose content the modules bring. The
// panel is on while any module with a section for it is, and shows those
// modules' sections stacked by `order` (island/views/SharedPanelView).
QtObject {
    // The shared panel's id: a string literal, a core view with `shared:
    // true` (gen.py checks)
    required property string panel
    // Its place in that panel, lowest first: an integer literal no other
    // section of the panel has (gen.py checks). The settings page places the
    // module's group by it too, at the panel's place in the dock.
    property int order
    // The section (extends island/PanelSection), as
    // Qt.resolvedUrl("<Name>.qml") of a file beside the manifest: gen.py
    // reads it from the manifest's text and writes the section into the
    // shared panel in generated/Panels.qml, a typed instance that exists
    // while the module is on
    property url view
    // The name and the icon (an Icons property) the settings page gives the
    // module's group when the module has no panel of its own: its first
    // section by `order` that sets a title
    property string title
    property string icon
}

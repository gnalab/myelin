pragma ComponentBehavior: Bound

import QtQuick

// A section a module adds to a shared panel: a panel the core declares once
// (registry/Views.qml, `shared: true`) whose content the modules bring. The
// panel is on while any module with a section for it is, and shows those
// modules' sections stacked by `order` (island/views/SharedPanelView).
QtObject {
    // The shared panel's id: a core view with `shared: true`
    required property string panel
    // Its place in that panel, lowest first (modulelist/Panels.qml gives its
    // section view this order through Modules.sectionOrder). The settings
    // page places the module's group by it too, at the panel's place in the
    // dock.
    property int order
    // The name and the icon (a Lucide name) the settings page gives the
    // module's group when the module has no panel of its own: its first
    // section by `order` that sets a title
    property string title
    property string icon
}

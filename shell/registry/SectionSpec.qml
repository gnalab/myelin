pragma ComponentBehavior: Bound

import QtQuick

// A section a module adds to a shared panel (Views, `shared: true`). The panel is on while any module
// with a section for it is, and stacks the sections by `order`.
QtObject {
    required property string panel
    // Lowest first; the settings page places the module's group by it too
    property int order
    // The settings page's group name and icon for a module without a panel (its first titled section)
    property string title
    property string icon
}

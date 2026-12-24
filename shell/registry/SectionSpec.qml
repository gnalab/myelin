pragma ComponentBehavior: Bound

import QtQuick

// A section a module adds to a shared panel (Views, `shared: true`); the panel is on while any module with a
// section for it is, and stacks them by `order`
QtObject {
    required property string panel
    // Its view's type, a .qml file in the module's folder (tools/modulelist.py lists it in modulelist/)
    property string view
    // Lowest first; the settings page places the module's group by it too
    property int order
    // The settings page's group name and icon for a module without a panel (its first titled section)
    property string title
    property string icon
}

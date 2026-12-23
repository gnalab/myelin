pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.patterns
import qs.theme

// A module's part of a shared panel (views/SharedPanelView); the file a SectionSpec names extends this. The
// lead (first present section) shows no title; the others show `title` over their content.
Item {
    id: root

    // Lowest first (Panels.qml sets it from SectionSpec.order)
    property int order: 0
    // False: left out of the panel (no room, no Divider)
    property bool present: true
    // The first present section (the panel sets it)
    property bool lead: false
    // As the lead, it is the panel's header and the rest scrolls under it at the panel's maximum
    property bool pinned: false
    property string title: ""
    // KeyHelp's rows: { keys, text }
    property var keys: []
    // Gets the keyboard when Tab moves here, and when the panel opens on it (takeKeys)
    property Item focusTarget: null
    // Set by the panel
    property bool panelActive: false
    default property alias content: body.data

    signal opened
    signal closed

    // The panel opened on this section (the lead, or PeekSpec.section; after every section's opened()).
    // `from`: that peek's data, else null. A section may override it.
    function takeKeys(from: var): void {
        focusTarget?.forceActiveFocus();
    }

    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column

        width: root.width
        spacing: 0

        // The heading alone (a Section without content)
        Section {
            visible: !root.lead && root.title !== ""
            title: root.title
        }

        ColumnLayout {
            id: body

            Layout.fillWidth: true
            spacing: Theme.panelGap
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick

import qs.patterns

// A module's part of a shared panel (views/SharedPanelView): a Section; the file a SectionSpec names extends
// this. The lead (first present section) shows no title; the others show `title` over their content.
Section {
    id: root

    // Lowest first (Panels.qml sets it from SectionSpec.order)
    property int order: 0
    // False: left out of the panel (no room, no Divider)
    property bool present: true
    // The first present section (the panel sets it)
    property bool lead: false
    // As the lead, it is the panel's header and the rest scrolls under it at the panel's maximum
    property bool pinned: false
    // KeyHelp's rows: { keys, text }
    property var keys: []
    // Gets the keyboard when Tab moves here, and when the panel opens on it (takeKeys)
    property Item focusTarget: null
    // Set by the panel
    property bool panelActive: false

    signal opened
    signal closed

    // The panel opened on this section (the lead, or PeekSpec.section; after every section's opened()).
    // `from`: that peek's data, else null. A section may override it.
    function takeKeys(from: var): void {
        focusTarget?.forceActiveFocus();
    }

    header.visible: !lead && title !== ""
}

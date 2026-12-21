pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.patterns
import qs.theme

// A module's part of a shared panel (views/SharedPanelView): the file a
// SectionSpec names extends this. The panel stacks the present sections by
// `order` with a Divider between two; the first is the lead, the panel's
// main control, which shows no title; every other one shows its `title`
// over its content. Content goes in a column, as in a PanelView.
Item {
    id: root

    readonly property string piece: "PanelSection"

    // Its place in the panel, lowest first (gen.py sets it from the
    // SectionSpec)
    property int order: 0
    // It has something to show; one that hasn't is left out of the panel
    // (no room, no Divider), e.g. no display to adjust
    property bool present: true
    // The first present section (the panel sets it)
    property bool lead: false
    // As the lead, it is the panel's header (PanelView.header) while the rest
    // scrolls under it at the panel's maximum (the wallpaper strip)
    property bool pinned: false
    // Its heading, shown unless it is the lead
    property string title: ""
    // The keys it takes: { keys, text } each, as KeyHelp's rows
    property var keys: []
    // The item the keyboard goes to when Tab moves to this section, and when
    // the panel opens on it (takeKeys)
    property Item focusTarget: null
    // The panel is the open one (the panel sets it)
    property bool panelActive: false
    default property alias content: body.data

    // The panel opened (became the active one), or closed
    signal opened
    signal closed

    // The panel opened on this section (the lead, or the one a peek's click
    // asked for: PeekSpec.section; after every section's opened()): it
    // takes the keyboard. `from`: that peek's data, else null. A section
    // may declare its own (no level focused, the peek's device first).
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

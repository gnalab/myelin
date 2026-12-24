pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme

// Tiles (Tile) in one line, lineGap apart, sharing its width evenly. `line`: what stands alone on a line above
// them (a switcher), the line's full width, groupGap above the tiles; in a panel's body or header a control
// there takes the form size (Place.js). A focus scope: a tile or the line holds the keyboard inside it.
FocusScope {
    id: root

    default property alias tiles: tileLine.data
    property alias line: lineSlot.data

    Layout.fillWidth: true
    implicitWidth: Math.max(lineSlot.implicitWidth, tileLine.implicitWidth)
    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column

        width: root.width
        spacing: 0

        ColumnLayout {
            id: lineSlot

            Layout.fillWidth: true
            // Room only while it shows a line and tiles follow
            Layout.bottomMargin: implicitHeight > 0 && tileLine.holds ? Theme.groupGap : 0
            spacing: Theme.groupGap

            onChildrenChanged: {
                for (const c of children)
                    c.Layout.fillWidth = true;
            }
        }

        RowLayout {
            id: tileLine

            // A Repeater is a child too: shown while there is a tile
            readonly property bool holds: Array.from(children).some(c => (c as Repeater) === null)

            Layout.fillWidth: true
            visible: holds
            spacing: Theme.lineGap
        }
    }
}

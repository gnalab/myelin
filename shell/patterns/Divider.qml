pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// The one separator between groups of a panel (and between a menu's groups):
// Theme.sectionLabelGap, a hairline across the whole width, the same gap
// again. Nothing else parts groups: no bare gap, no hairline with margins of
// its own.
Item {
    id: root

    readonly property string piece: "Divider"

    Layout.fillWidth: true
    implicitHeight: 2 * Theme.sectionLabelGap + line.implicitHeight

    Hairline {
        id: line

        y: Theme.sectionLabelGap
        width: root.width
        height: implicitHeight
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// The one separator between groups of a panel or menu: a gap, a full-width hairline, the same gap.
Item {
    id: root

    Layout.fillWidth: true
    implicitHeight: 2 * Theme.sectionLabelGap + line.implicitHeight

    Hairline {
        id: line

        y: Theme.sectionLabelGap
        width: root.width
        height: implicitHeight
    }
}

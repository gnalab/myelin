pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.ui.widgets

// The separator between groups of a panel or menu: a gap, a full-width hairline, the same gap
Item {
    id: root

    Layout.fillWidth: true
    implicitHeight: 2 * Theme.groupGap + line.implicitHeight

    Hairline {
        id: line

        y: Theme.groupGap
        width: root.width
        height: implicitHeight
    }
}

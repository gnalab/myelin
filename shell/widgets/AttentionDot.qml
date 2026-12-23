pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// The mark of a tray item that needs attention: an accent dot, centred Theme.gapTight below `under` (its
// parent or a sibling) when set
Rectangle {
    id: root

    property Item under: null

    anchors.horizontalCenter: under?.horizontalCenter
    anchors.top: under?.bottom
    anchors.topMargin: under !== null ? Theme.gapTight : 0
    implicitWidth: Theme.attentionDot
    implicitHeight: Theme.attentionDot
    radius: width / 2
    color: Theme.accentInk
}

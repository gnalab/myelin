pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme

// The 1 px line under the search line (Field). Only there: between groups
// the one separator is the Divider (8, its line, 8). The views that still
// part groups with it (notifications, server, network) move to the Divider.
Rectangle {
    readonly property string piece: "Hairline"

    Layout.fillWidth: true
    implicitHeight: 1
    color: Theme.hairline
}

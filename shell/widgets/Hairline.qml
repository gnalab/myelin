pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme

// The 1 px line under a search Field
Rectangle {

    Layout.fillWidth: true
    implicitHeight: 1
    color: Theme.hairline
}

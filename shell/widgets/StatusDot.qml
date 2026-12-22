pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

Rectangle {
    readonly property string piece: "StatusDot"

    implicitWidth: Theme.statusDot
    implicitHeight: Theme.statusDot
    radius: width / 2
}

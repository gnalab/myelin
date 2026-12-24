pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme

// The 1 px line: a header's bottom edge, a footer's top edge, a Divider's middle
Rectangle {

    Layout.fillWidth: true
    implicitHeight: 1
    color: Theme.hairline
}

pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

// The "changed" mark after a label: a small dot in the accent ink (a row's `tag`)
Rectangle {
    implicitWidth: Theme.markSize
    implicitHeight: Theme.markSize
    radius: width / 2
    color: Theme.accentInk
}

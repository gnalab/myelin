pragma ComponentBehavior: Bound

import QtQuick

import qs.theme

import "../../lib/Place.js" as Place

// A 1 px line standing up between two parts of a line, as tall as where it stands says (Place.js): in the
// dock between its sections (Theme.dockDividerHeight), else a bar's status divider (Theme.statusDividerHeight).
// The line it stands in gives the gap on either side.
Rectangle {
    id: root

    readonly property string standsIn: Place.of(root)

    implicitWidth: 1
    implicitHeight: standsIn === "dock" ? Theme.dockDividerHeight : Theme.statusDividerHeight
    color: Theme.divider
}

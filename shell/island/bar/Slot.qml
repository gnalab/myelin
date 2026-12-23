pragma ComponentBehavior: Bound

import QtQuick

import qs.registry
import qs.theme

// One part of a zone, after its divider when it has one
Row {
    id: slot

    required property string modelData
    required property int index
    required property Zone owner

    // null for a name no part has or whose module is off
    readonly property BarPart part: loader.item as BarPart
    readonly property bool shown: part !== null && part.shown
    readonly property bool status: BarParts.isStatus(modelData)
    readonly property bool divided: shown && owner.dividedAt(index)
    // Its divider and its part's naturalWidth
    readonly property real naturalWidth: shown ? (divided ? 1 + spacing : 0) + part.naturalWidth : 0
    // Also checks the name: while the settings change, foldAt may point at a slot about to go
    readonly property bool folds: owner.foldAt === index && modelData === BarParts.folding

    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    spacing: owner.spacing
    visible: shown

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        visible: slot.divided
        width: 1
        height: Theme.statusDividerHeight
        color: Theme.divider
    }

    Loader {
        id: loader

        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: slot.owner.parts[slot.modelData]
    }

    // Only the folding part gets `room`, never below 0 (-1: it doesn't fold)
    Binding {
        target: slot.folds ? slot.part : null
        property: "room"
        value: Math.max(0, slot.owner.foldRoom)
    }
}

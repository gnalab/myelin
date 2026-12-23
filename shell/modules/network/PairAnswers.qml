pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.theme

import "PairKinds.js" as PairKinds

// Answers to the open pairing request, in the view's prompt and the peek: Reject / Pair for a code to
// confirm, Reject / Allow for a device pairing from its side or asking for a service, Cancel / Pair for
// a code typed here (`typed`), Cancel alone for a code shown to type on the device (stops the pairing).
RowLayout {
    id: root

    property string typed: ""
    // Button.size: "form" on a box's action line
    property string size: "row"

    readonly property string request: Bluez.requestKind
    readonly property bool entry: PairKinds.entry.includes(request)
    readonly property bool display: PairKinds.display.includes(request)

    // Only as wide as its buttons (a nested layout would fill the row)
    Layout.fillWidth: false
    spacing: Theme.rowPadding

    Button {
        size: root.size
        text: root.entry || root.display ? "Cancel" : "Reject"
        onClicked: Bluez.reject()
    }

    Button {
        size: root.size
        visible: !root.display
        kind: "primary"
        text: root.entry || root.request === "confirm" ? "Pair" : "Allow"
        onClicked: root.entry ? Bluez.submit(root.typed) : Bluez.accept()
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.ui.controls
import qs.ui.patterns
import qs.ui.widgets

import "PairKinds.js" as PairKinds

// The open pairing request's form under its row (PairRequest): a Code line when a code is typed here, then
// the answers (PairKinds labels). In an open box at the panel's end, or under the request's row at its device.
Form {
    id: root

    readonly property bool codeOpen: PairKinds.entry.includes(Bluez.requestKind)
    readonly property alias code: field

    function valid(text: string): bool {
        // PIN: BlueZ counts bytes; printable ASCII keeps characters = bytes
        return Bluez.requestKind === "pin" ? /^[\x20-\x7e]{1,16}$/.test(text) : /^[0-9]{1,6}$/.test(text);
    }

    // A passkey refuses anything typed but digits (keys that edit or move, and shortcuts, go on)
    function refuses(event: var): bool {
        return Bluez.requestKind === "passkey" && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) && /[^\x00-\x1f\x7f0-9]/.test(event.text);
    }

    // A new request, the panel closed
    function clear(): void {
        field.text = "";
    }

    Connections {
        target: Bluez

        function onRequestKindChanged(): void {
            root.clear();
        }
    }

    FormRow {
        label: "Code"
        visible: root.codeOpen

        Field {
            id: field

            Layout.fillWidth: true
            maximumLength: Bluez.requestKind === "passkey" ? 6 : 16
            keyFilter: event => root.refuses(event)
            onAccepted: Bluez.submit(field.text)
            onCancelled: Bluez.reject()
        }
    }

    FormActions {
        Label {
            Layout.fillWidth: true
            text: root.codeOpen && field.text !== "" && !root.valid(field.text) ? (Bluez.requestKind === "pin" ? "1–16 characters" : "Up to 6 digits") : ""
            role: "secondary"
            tone: "warn"
        }

        Button {
            text: PairKinds.rejectLabel(Bluez.requestKind)
            onClicked: Bluez.reject()
        }

        Button {
            visible: text !== ""
            kind: "primary"
            text: PairKinds.acceptLabel(Bluez.requestKind)
            onClicked: root.codeOpen ? Bluez.submit(field.text) : Bluez.accept()
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

import "PairKinds.js" as PairKinds

// The open Bluetooth pairing request (Bluez) as the lines of an open box:
// its head row (who asks and for what; the code to confirm or to type on
// the device as its second line, spaced in threes, the digits typed there
// lit; a known service's name), a Code form line where a code is typed
// here (a passkey takes digits only), then the action line: what is wrong
// with the code at its start, the answers at its end at the form height
// (PairAnswers). `lead`: the head's glyph (an Icons path; the device's type
// where it is known). `nested`: it stands at its device's row in the Pair
// new device box, the head that row (the device's name; what to do under
// it).
ColumnLayout {
    id: root

    property string lead: Icons.bluetooth
    property bool nested: false
    // A code is typed here
    readonly property bool codeOpen: PairKinds.entry.includes(Bluez.requestKind)
    readonly property alias code: field

    // The request's title: who asks, and for what
    function title(): string {
        const name = Bluez.requestName;
        switch (Bluez.requestKind) {
        case "confirm":
        case "authorize":
            return `${name} wants to pair`;
        case "displayPasskey":
        case "displayPin":
            return `Type on ${name}`;
        case "passkey":
        case "pin":
            return `Code for ${name}`;
        case "service":
            return `${name} wants to connect`;
        }
        return "";
    }

    // The head's second line: the code to confirm, or to type on the device;
    // a service's name when it is a known one
    readonly property string second: {
        const kind = Bluez.requestKind;
        if (kind === "service")
            return PairKinds.serviceName(Bluez.requestUuid);
        if (kind !== "confirm" && !PairKinds.display.includes(kind))
            return "";
        return "Code " + PairKinds.code(Bluez.requestCode, 0, "", c => c);
    }
    // The digits typed on the device so far, lit (as the row lights a
    // search's letters: [start, end) in the second line)
    readonly property var typedRange: {
        const lit = Bluez.requestKind === "displayPasskey" ? Bluez.requestEntered : 0;
        if (lit <= 0 || second === "")
            return [];
        let end = "Code ".length, digits = 0;
        while (end < second.length && digits < lit) {
            if (second[end] !== " ")
                digits++;
            end++;
        }
        return [["Code ".length, end]];
    }

    function valid(text: string): bool {
        // PIN: BlueZ counts bytes; printable ASCII keeps characters = bytes
        return Bluez.requestKind === "pin" ? /^[\x20-\x7e]{1,16}$/.test(text) : /^[0-9]{1,6}$/.test(text);
    }

    // The Code field's keys: a passkey refuses anything typed but digits
    // (keys that edit or move, and shortcuts, go on)
    function refuses(event: var): bool {
        return Bluez.requestKind === "passkey" && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) && /[^\x00-\x1f\x7f0-9]/.test(event.text);
    }

    // The Code field empties (a new request, the panel closed)
    function clear(): void {
        field.text = "";
    }

    Layout.fillWidth: true
    spacing: Theme.gapMedium

    Connections {
        target: Bluez

        function onRequestKindChanged(): void {
            root.clear();
        }
    }

    ItemRow {
        clickable: false
        title: root.nested ? Bluez.requestName : root.title()
        subtitle: root.second !== "" || !root.nested ? root.second : root.codeOpen ? "Type the code it shows" : "Wants to pair"
        subtitleMatches: root.typedRange

        lead: Icon {
            path: root.lead
            color: Theme.accentInk
        }
    }

    FormRow {
        label: "Code"
        visible: root.codeOpen

        Field {
            id: field

            Layout.fillWidth: true
            boxed: true
            maximumLength: Bluez.requestKind === "passkey" ? 6 : 16
            keyFilter: event => root.refuses(event)
            onAccepted: Bluez.submit(field.text)
            onCancelled: Bluez.reject()
        }
    }

    // What is wrong with the code; then the answers
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Theme.rowPadding
        Layout.rightMargin: Theme.rowPadding
        Layout.bottomMargin: Theme.gapSmall
        spacing: Theme.gap

        Label {
            Layout.fillWidth: true
            text: root.codeOpen && field.text !== "" && !root.valid(field.text) ? (Bluez.requestKind === "pin" ? "1–16 characters" : "Up to 6 digits") : ""
            role: "secondary"
            tone: "warn"
        }

        PairAnswers {
            size: "form"
            typed: field.text
        }
    }
}

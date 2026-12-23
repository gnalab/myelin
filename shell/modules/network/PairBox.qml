pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

import "PairKinds.js" as PairKinds

// The open pairing request as an open box: the head row (who asks, the code or service), a Code line
// when a code is typed here, then the answers (PairAnswers). `nested`: at its device's row.
ColumnLayout {
    id: root

    property string lead: "bluetooth"
    property bool nested: false
    readonly property bool codeOpen: PairKinds.entry.includes(Bluez.requestKind)
    readonly property alias code: field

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

    // The code to confirm or to type on the device; a known service's name
    readonly property string second: {
        const kind = Bluez.requestKind;
        if (kind === "service")
            return PairKinds.serviceName(Bluez.requestUuid);
        if (kind !== "confirm" && !PairKinds.display.includes(kind))
            return "";
        return "Code " + PairKinds.code(Bluez.requestCode, 0, "", c => c);
    }
    // Digits typed on the device so far, lit: [start, end) in the second line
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

    // A passkey refuses anything typed but digits (keys that edit or move, and shortcuts, go on)
    function refuses(event: var): bool {
        return Bluez.requestKind === "passkey" && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) && /[^\x00-\x1f\x7f0-9]/.test(event.text);
    }

    // A new request, the panel closed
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
            name: root.lead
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

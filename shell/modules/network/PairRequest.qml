pragma ComponentBehavior: Bound

import QtQuick

import qs.ui.patterns
import qs.services
import qs.theme

import "PairKinds.js" as PairKinds

// The open pairing request's row: who asks, with the code to confirm or to type on the device, or the service
// it asks for, as its second line (two lines, also with none). `nested`: at its device's row, the device's
// name with what to do as its second line. Its glyph: Bluetooth's, or the device's.
ItemRow {
    id: root

    property bool nested: false

    function heading(): string {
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

    lines: 2
    clickable: false
    title: root.nested ? Bluez.requestName : root.heading()
    subtitle: root.second !== "" || !root.nested ? root.second : PairKinds.entry.includes(Bluez.requestKind) ? "Type the code it shows" : "Wants to pair"
    subtitleMatches: root.typedRange

    glyph: "bluetooth"
    glyphColor: Theme.accentInk
}

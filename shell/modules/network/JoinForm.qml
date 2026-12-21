pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.island
import qs.lib
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// The form lines of an open Wi-Fi box, under its head row (design "Connect"
// G): every line a form line, its label on the label column. `kind` says
// which: "" the connected network's details (Address, Band, Speed; Forget
// and Disconnect), "password" a new network's key (joined through
// Quickshell), "enterprise" a new 802.1X network from the list, "other" a
// hidden network (Name, Security, then the key or the 802.1X lines); the
// last two join through nmcli, their optional lines always shown, the CA
// file's field with Browse (`picker`, a CaPicker, while zenity is there).
// The box ends with one action line: a hint, a warning or the failure at
// its start (a refused key says so on the row instead), the buttons at its
// end at the form height. A form that can't work without nmcli shows its
// Missing in place of the lines, Cancel stays.
//
// The fields and the choices are kept here: a scan that re-sorts the list
// or drops the network keeps what is typed. reset() empties them; what was
// typed goes nowhere but to Network (the key on stdin through nmcli or
// Quickshell), never into a log or a setting.
ColumnLayout {
    id: root

    property string kind: ""
    // The network's name ("" for "other")
    property string ssid: ""
    // The open network as scanned (null while a scan has dropped it) and as
    // shown (its snapshot then)
    property var scanned: null
    property var network: null
    property CaPicker picker: null

    // The form's choices; security only for "other"
    property string security: "psk"
    property string eap: "peap"
    property string phase2: "mschapv2"
    property string ca: "system"
    // Why the last nmcli join failed; cleared by the next try
    property string message: ""
    // The eye in the password field
    property alias passwordShown: passwordField.revealed
    readonly property var fields: [ssidField, userField, passwordField, caPathField, domainField, anonField]
    readonly property alias caPath: caPathField

    readonly property bool needsNmcli: kind === "enterprise" || kind === "other"
    readonly property bool nmcliMissing: needsNmcli && !Network.nmcliAvailable
    readonly property string formSecurity: kind === "password" ? "psk" : kind === "enterprise" ? "eap" : kind === "other" ? security : ""
    // The parts that show: the fields (not without nmcli where it needs
    // it), the SSID, the 802.1X ones, the key, the CA file
    readonly property bool showFields: kind !== "" && !nmcliMissing
    readonly property bool showSsid: showFields && kind === "other"
    readonly property bool showEap: showFields && formSecurity === "eap"
    readonly property bool showPassword: showFields && formSecurity !== "open"
    readonly property bool showCaFile: showEap && ca === "file"
    // Connecting: Join hides, the fields are read-only, Cancel stays (and
    // ends the attempt)
    readonly property bool busy: kind === "password" ? network !== null && (Network.joining(network) || network.stateChanging) : needsNmcli && Network.joinBusy
    readonly property var options: ({
            ssid: kind === "other" ? ssidField.text : ssid,
            hidden: kind === "other",
            security: formSecurity,
            password: passwordField.text,
            eap: eap,
            phase2: phase2,
            identity: userField.text,
            anonymousIdentity: anonField.text,
            ca: ca,
            caPath: caPathField.text,
            domain: domainField.text
        })
    // Join waits until nothing is missing or wrong (a key's network: until
    // a scan finds it again)
    readonly property bool ready: !busy && (kind === "password" ? scanned !== null && Network.keyValid(scanned, passwordField.text) : Network.canJoin && !Network.joinMissing(options) && Network.joinProblem(options) === "")
    // The action line's start: { text, bad } (bad: a failure, else a
    // warning)
    readonly property var hint: {
        if (kind === "" || nmcliMissing)
            return {
                text: "",
                bad: false
            };
        if (kind === "password")
            return {
                text: scanned === null ? "Out of range" : Network.keyHint(scanned, passwordField.text),
                bad: false
            };
        if (message !== "")
            return {
                text: message,
                bad: true
            };
        const problem = Network.joinProblem(options);
        return {
            text: problem !== "" ? problem : formSecurity === "eap" && ca === "none" ? "Server not verified" : "",
            bad: false
        };
    }
    // The connected network's details that are known, as lines
    readonly property var detailLines: {
        const d = Network.details;
        const lines = [];
        if (d.address)
            lines.push({
                label: "Address",
                value: d.address
            });
        if (d.frequency > 0)
            lines.push({
                label: "Band",
                value: bandText(d.frequency) + (d.channel > 0 ? ` · channel ${d.channel}` : "")
            });
        if (d.rate > 0)
            lines.push({
                label: "Speed",
                value: Format.bitrate(d.rate)
            });
        return lines;
    }
    readonly property var phase2Labels: ({
            mschapv2: "MSCHAPv2",
            gtc: "GTC",
            pap: "PAP",
            mschap: "MSCHAP",
            chap: "CHAP"
        })

    // Cancel, Esc: the box closes (the attempt it started ends first)
    signal closed
    // A field took the keyboard (or a line changed): show it
    signal revealAsked

    // A frequency in MHz as its band
    function bandText(mhz: int): string {
        return mhz < 3000 ? "2.4 GHz" : mhz < 5925 ? "5 GHz" : mhz < 7125 ? "6 GHz" : `${Math.round(mhz / 1000)} GHz`;
    }

    function reset(): void {
        for (const field of fields)
            field.text = "";
        security = "psk";
        eap = "peap";
        phase2 = "mschapv2";
        ca = "system";
        message = "";
        passwordShown = false;
    }

    // The caret in the first empty field; after a refused key or login the
    // password selected for retyping
    function focusFirst(): void {
        if (kind === "" || nmcliMissing)
            return;
        const refused = kind === "password" ? network !== null && Network.failed(network) : message !== "";
        if (refused && showPassword) {
            passwordField.selectAll();
            return;
        }
        // Shown or about to show (the panel may still be fading in)
        const shown = [[ssidField, showSsid], [userField, showEap], [passwordField, showPassword], [caPathField, showCaFile]].filter(f => f[1]).map(f => f[0]);
        const empty = shown.find(f => f.text === "") ?? shown[shown.length - 1];
        if (empty)
            empty.forceActiveFocus();
    }

    // The field that has the keyboard, else null
    function focusedLine(): Item {
        return fields.find(f => f.activeFocus && f.visible)?.parent ?? null;
    }

    function submit(): void {
        if (!ready)
            return;
        if (kind === "password") {
            Network.connectWithPassword(scanned, passwordField.text);
        } else {
            message = "";
            Network.join(options);
        }
    }

    // Cancel: ends the attempt the form started (one at a time), then the
    // box closes
    function cancel(): void {
        if (busy) {
            if (needsNmcli)
                Network.cancelJoin();
            else
                Network.cancel(network);
        }
        closed();
    }

    function pickEap(value: string): void {
        eap = value;
        if (!Network.phase2Methods[value].includes(phase2))
            phase2 = Network.phase2Methods[value][0];
    }

    // Browse: the chooser opens on the focused output (niri places a new
    // window there, at its first configure), so the focus goes to the
    // island's monitor first
    function browse(): void {
        if (!picker)
            return;
        Focus.island();
        picker.pick(caPathField.text);
    }

    // The file picked in the chooser, while the CA file's field still shows
    // (else it is dropped: another tab or form took its place meanwhile)
    function picked(path: string): void {
        if (!visible || !showCaFile)
            return;
        caPathField.text = path;
        Qt.callLater(caPathField.forceActiveFocus);
    }

    Layout.fillWidth: true
    spacing: Theme.gapMedium

    // The form, as its FormFields and Choices take it: read-only while it
    // connects; Enter joins once nothing is missing, Esc closes the box; a
    // focused field asks to be shown
    QtObject {
        id: joinForm

        readonly property bool busy: root.busy

        function submit(): void {
            root.submit();
        }

        function cancel(): void {
            root.cancel();
        }

        function reveal(): void {
            root.revealAsked();
        }
    }

    // nmcli is missing: the form can't work
    Missing {
        tool: root.nmcliMissing ? {
            cmd: "nmcli",
            text: "nmcli not found",
            reason: "Wi-Fi needs NetworkManager"
        } : null
    }

    // The connected network's details
    Repeater {
        model: root.kind === "" ? root.detailLines : []

        delegate: FormRow {
            id: line

            required property var modelData

            label: modelData.label

            // As high as a form line's field
            Label {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.formHeight
                verticalAlignment: Text.AlignVCenter
                text: line.modelData.value
                textFormat: Text.PlainText
                fit: "value"
            }
        }
    }

    FormRow {
        label: "Name (SSID)"
        visible: root.showSsid

        FormField {
            id: ssidField

            Layout.fillWidth: true
            form: joinForm
        }
    }

    FormRow {
        label: "Security"
        visible: root.showSsid

        Choice {
            form: joinForm
            size: "form"
            options: [
                {
                    value: "open",
                    label: "Open"
                },
                {
                    value: "psk",
                    label: "WPA2/3"
                },
                {
                    value: "eap",
                    label: "802.1X"
                }
            ]
            value: root.security
            onChosen: value => root.security = value
        }
    }

    FormRow {
        label: "Method"
        visible: root.showEap

        Choice {
            form: joinForm
            size: "form"
            options: [
                {
                    value: "peap",
                    label: "PEAP"
                },
                {
                    value: "ttls",
                    label: "TTLS"
                }
            ]
            value: root.eap
            onChosen: value => root.pickEap(value)
        }
    }

    FormRow {
        label: "Inner auth"
        visible: root.showEap

        Choice {
            form: joinForm
            size: "form"
            options: Network.phase2Methods[root.eap].map(m => ({
                        value: m,
                        label: root.phase2Labels[m]
                    }))
            value: root.phase2
            onChosen: value => root.phase2 = value
        }
    }

    FormRow {
        label: "Username"
        visible: root.showEap

        FormField {
            id: userField

            Layout.fillWidth: true
            form: joinForm
        }
    }

    FormRow {
        label: "Password"
        visible: root.showPassword

        FormField {
            id: passwordField

            Layout.fillWidth: true
            form: joinForm
            password: true
        }
    }

    FormRow {
        label: "CA certificate"
        visible: root.showEap

        Choice {
            form: joinForm
            size: "form"
            options: [
                {
                    value: "system",
                    label: "System"
                },
                {
                    value: "file",
                    label: "File"
                },
                {
                    value: "none",
                    label: "None"
                }
            ]
            value: root.ca
            onChosen: value => root.ca = value
        }
    }

    // The path field and Browse at the form height (Controls B), Browse
    // while zenity is there
    FormRow {
        label: "CA file"
        visible: root.showCaFile

        FormField {
            id: caPathField

            Layout.fillWidth: true
            form: joinForm
            placeholder: "/path/to/ca.pem"
            browse: Network.pickerAvailable && root.picker !== null
            onBrowseClicked: {
                if (!root.busy && !(root.picker?.running ?? false))
                    root.browse();
            }
        }
    }

    FormRow {
        label: "Domain"
        visible: root.showEap

        FormField {
            id: domainField

            Layout.fillWidth: true
            form: joinForm
            placeholder: "optional"
        }
    }

    FormRow {
        label: "Anonymous id"
        visible: root.showEap

        FormField {
            id: anonField

            Layout.fillWidth: true
            form: joinForm
            placeholder: "optional"
        }
    }

    // The action line: the hint or the failure at its start, the buttons at
    // its end (the primary nearest the edge)
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Theme.rowPadding
        Layout.rightMargin: Theme.rowPadding
        spacing: Theme.gap

        Label {
            Layout.fillWidth: true
            text: root.hint.text
            textFormat: Text.PlainText
            role: "secondary"
            tone: root.hint.bad ? "bad" : "warn"
            wrapMode: Text.Wrap
            maximumLineCount: 3
        }

        Button {
            visible: root.kind === "" && root.network !== null && root.network.known
            size: "form"
            text: "Forget"
            onClicked: Network.forget(root.network)
        }

        Button {
            visible: root.kind === ""
            size: "form"
            text: "Disconnect"
            onClicked: Network.disconnect(root.network)
        }

        Button {
            visible: root.kind !== ""
            size: "form"
            text: "Cancel"
            onClicked: root.cancel()
        }

        // Dimmed until nothing is missing
        Button {
            visible: root.showFields && !root.busy
            size: "form"
            kind: "primary"
            text: "Join"
            enabled: root.ready
            onClicked: root.submit()
        }
    }
}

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

import "../../lib/Exit.js" as Exit

// The form lines of an open Wi-Fi box, by `kind`: "" the connected network's
// details, "password" a new network's key, "enterprise" a new 802.1X network,
// "other" a hidden one (the last two through nmcli). What was typed goes only to
// Network (the key on stdin), never into a log or a setting.
ColumnLayout {
    id: root

    property string kind: ""
    property string ssid: ""
    // As scanned (null once a scan dropped it) and as shown
    property var scanned: null
    property var network: null
    property CaPicker picker: null

    // security only for "other"
    property string security: "psk"
    property string eap: "peap"
    property string phase2: "mschapv2"
    property string ca: "system"
    property string message: ""
    property alias passwordShown: passwordField.revealed
    readonly property var fields: [ssidField, userField, passwordField, caPathField, domainField, anonField]
    readonly property alias caPath: caPathField

    readonly property bool needsNmcli: kind === "enterprise" || kind === "other"
    readonly property bool nmcliMissing: needsNmcli && !Network.nmcliAvailable
    readonly property string formSecurity: kind === "password" ? "psk" : kind === "enterprise" ? "eap" : kind === "other" ? security : ""
    readonly property bool showFields: kind !== "" && !nmcliMissing
    readonly property bool showSsid: showFields && kind === "other"
    readonly property bool showEap: showFields && formSecurity === "eap"
    readonly property bool showPassword: showFields && formSecurity !== "open"
    readonly property bool showCaFile: showEap && ca === "file"
    // Connecting: read-only, Join hidden, Cancel ends the attempt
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
    // A key's network also waits until a scan finds it again
    readonly property bool ready: !busy && (kind === "password" ? scanned !== null && Network.keyValid(scanned, passwordField.text) : Network.canJoin && !Network.joinMissing(options) && Network.joinProblem(options) === "")
    // { text, bad } (bad: a failure, else a warning)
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

    signal closed
    signal revealAsked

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

    // After a refused key or login the password is selected for retyping
    function focusFirst(): void {
        if (kind === "" || nmcliMissing)
            return;
        const refused = kind === "password" ? network !== null && Network.failed(network) : message !== "";
        if (refused && showPassword) {
            passwordField.selectAll();
            return;
        }
        // The panel may still be fading in
        const shown = [[ssidField, showSsid], [userField, showEap], [passwordField, showPassword], [caPathField, showCaFile]].filter(f => f[1]).map(f => f[0]);
        const empty = shown.find(f => f.text === "") ?? shown[shown.length - 1];
        if (empty)
            empty.forceActiveFocus();
    }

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

    // niri opens the chooser on the focused output: focus the island's first
    function browse(): void {
        if (!picker)
            return;
        Focus.island();
        picker.pick(caPathField.text);
    }

    // Dropped when another tab or form took the CA field's place meanwhile
    function picked(path: string): void {
        if (!visible || !showCaFile)
            return;
        caPathField.text = path;
        Qt.callLater(caPathField.forceActiveFocus);
    }

    Layout.fillWidth: true
    spacing: Theme.gapMedium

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

    Missing {
        tool: root.nmcliMissing ? Exit.notFound("nmcli", "Wi-Fi needs NetworkManager") : null
    }

    Repeater {
        model: root.kind === "" ? root.detailLines : []

        delegate: FormRow {
            id: line

            required property var modelData

            label: modelData.label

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

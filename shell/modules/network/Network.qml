pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Io

import qs.lib
import qs.services

import "JoinRules.js" as JoinRules

// NetworkManager through Quickshell.Networking (wired, Wi-Fi, saved, open and
// Personal networks), and through the system's nmcli for what Quickshell can't
// create (802.1X, hidden SSIDs; join()). Secrets never go on a command line. One
// attempt at a time. Views must not import Quickshell.Networking: its type
// Network would shadow this singleton.
Singleton {
    id: root

    readonly property bool available: Networking.backend !== NetworkBackendType.None

    // Quickshell 0.3.2's type info declares the models opaque; `values` works at runtime
    // qmllint disable missing-property
    readonly property var allDevices: Networking.devices.values
    readonly property var wifiNetworks: wifiDevice ? wifiDevice.networks.values : []
    // qmllint enable missing-property

    readonly property WifiDevice wifiDevice: pickDevice(DeviceType.Wifi)
    readonly property WiredDevice wiredDevice: pickDevice(DeviceType.Wired)

    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiHardwareEnabled: Networking.wifiHardwareEnabled
    // Set while the view is open: scanning (else only saved and active networks)
    property bool scanWanted: false
    // Sorted by keys that rarely change (signal in 4 steps), so rows don't jump; hidden SSIDs left out
    readonly property var networks: sortNetworks(wifiNetworks.filter(n => n.name !== ""))
    readonly property WifiNetwork activeWifi: networks.find(n => n.connected) ?? null
    readonly property string activeName: activeWifi ? activeWifi.name : ""
    property string failedName: ""

    // Cleared when nmcli fails to start for a join
    property bool nmcliAvailable: Tools.path("nmcli") !== ""
    property bool joinBusy: false
    // Why the last join failed; empty while busy, after success and after a cancel
    property string joinError: ""
    readonly property bool canJoin: nmcliAvailable && !joinBusy
    readonly property bool pickerAvailable: Tools.path("zenity") !== ""
    readonly property var phase2Methods: JoinRules.phase2Methods

    // Ends every join that started, also a cancelled one (ok false, no error)
    signal joinFinished(bool ok)

    // { address (local IPv4), frequency (MHz), channel, rate (Mb/s) }; empty without nmcli
    property var details: ({})

    readonly property bool hasWired: wiredDevice !== null
    readonly property bool wiredLink: wiredDevice ? wiredDevice.hasLink : false
    readonly property bool wiredConnected: wiredDevice ? wiredDevice.connected && wiredDevice.hasLink : false
    // Mb/s; 0 while unknown
    readonly property int wiredSpeed: wiredDevice ? wiredDevice.linkSpeed : 0

    // Unknown while NetworkManager's check is off: then any connected device counts
    readonly property bool online: Networking.connectivity === NetworkConnectivity.Full || Networking.connectivity === NetworkConnectivity.Unknown && allDevices.some(d => d.connected)
    readonly property bool limited: Networking.connectivity === NetworkConnectivity.Limited || Networking.connectivity === NetworkConnectivity.Portal

    // The attempt watched for failure (var: a test hands in a stand-in)
    property var attempt: null
    property var settingsBefore: []
    property bool attemptWithKey: false
    property bool attemptCancelled: false
    property WifiDevice scanning: null

    // The running join. pendingSecrets is kept only until written to stdin; joinId
    // tells a queued step of an ended join from the current one.
    property string joinName: ""
    property string joinKind: ""
    property string joinUuid: ""
    property string joinStage: ""
    property var upCommand: []
    property string pendingSecrets: ""
    property int joinId: 0
    property bool stepStarted: false
    // Set by cancelJoin() and the timeout; abortError is what the form shows
    property bool aborted: false
    property string abortError: ""
    property var deleteQueue: []

    function pickDevice(type: int): var {
        const list = allDevices.filter(d => d.type === type);
        return list.find(d => d.connected) ?? (type === DeviceType.Wired ? list.find(d => d.hasLink) : undefined) ?? list[0] ?? null;
    }

    function signalBars(n: var): int {
        return Math.min(4, 1 + Math.floor(n.signalStrength * 4));
    }

    function sortNetworks(list: var): var {
        return list.sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (signalBars(b) - signalBars(a)) || a.name.localeCompare(b.name));
    }

    function setWifi(enabled: bool): void {
        Networking.wifiEnabled = enabled;
    }

    function secured(n: var): bool {
        return n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe;
    }

    // WPA/WPA2/WPA3-Personal (connectWithPsk takes only these)
    function takesKey(n: var): bool {
        return n.security === WifiSecurityType.WpaPsk || n.security === WifiSecurityType.Wpa2Psk || n.security === WifiSecurityType.Sae;
    }

    // WPA/WPA2-Enterprise; Suite-B 192 (EAP-TLS), dynamic WEP and LEAP not offered
    function enterprise(n: var): bool {
        return n.security === WifiSecurityType.Wpa2Eap || n.security === WifiSecurityType.WpaEap;
    }

    function joinable(n: var): bool {
        return !n.known && enterprise(n) && nmcliAvailable;
    }

    function joining(n: var): bool {
        return joinBusy && n.name === joinName;
    }

    function supported(n: var): bool {
        return n.known || n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe || takesKey(n) || joinable(n);
    }

    // New Personal network, or the last attempt on it failed (key changed)
    function asksPassword(n: var): bool {
        return takesKey(n) && (!n.known || failedName === n.name);
    }

    // 8-63 bytes or 64 hex digits (SAE any length); NetworkManager refuses others silently
    function keyValid(n: var, key: string): bool {
        return key !== "" && keyHint(n, key) === "";
    }

    function keyHint(n: var, key: string): string {
        return n.security === WifiSecurityType.Sae ? "" : pskHint(key);
    }

    function pskHint(key: string): string {
        return JoinRules.pskHint(key);
    }

    // NetworkManager counts bytes, not characters
    function byteLength(text: string): int {
        return JoinRules.byteLength(text);
    }

    function failed(n: var): bool {
        return failedName === n.name && !joining(n) && !n.connected && !n.stateChanging;
    }

    // "" for a new open or Personal network (the lock tells them apart)
    function stateText(n: var): string {
        if (joining(n))
            return "Joining";
        if (n.connected)
            return "Connected";
        if (n.state === ConnectionState.Connecting)
            return "Connecting";
        if (n.state === ConnectionState.Disconnecting)
            return "Disconnecting";
        if (failed(n))
            return takesKey(n) ? "Wrong password?" : "Failed";
        if (n.known)
            return "Saved";
        if (enterprise(n))
            return nmcliAvailable ? "Enterprise" : "Needs nmcli for 802.1X";
        if (n.security === WifiSecurityType.StaticWep || n.security === WifiSecurityType.DynamicWep)
            return "WEP · unsupported";
        return supported(n) ? "" : "Unsupported";
    }

    function securityText(n: var): string {
        switch (n.security) {
        case WifiSecurityType.Sae:
            return "WPA3";
        case WifiSecurityType.Wpa2Psk:
            return "WPA2";
        case WifiSecurityType.WpaPsk:
            return "WPA";
        case WifiSecurityType.Wpa2Eap:
        case WifiSecurityType.WpaEap:
            return "802.1X";
        case WifiSecurityType.StaticWep:
        case WifiSecurityType.DynamicWep:
            return "WEP";
        case WifiSecurityType.Owe:
            return "OWE";
        }
        return "Open";
    }

    // Takes var: the linter can't resolve the type of a typed network's state
    function disconnected(n: var): bool {
        return n.state === ConnectionState.Disconnected;
    }

    function networkByName(name: string): var {
        return networks.find(n => n.name === name) ?? null;
    }

    // Quickshell only logs an error for a connected or changing network, hence the checks
    function connect(n: var): void {
        if (!n || joining(n) || n.connected || n.stateChanging || !supported(n))
            return;
        begin(n, false);
        n.connect();
    }

    function connectWithPassword(n: var, key: string): void {
        if (!n || joining(n) || n.connected || n.stateChanging || !takesKey(n) || !keyValid(n, key))
            return;
        begin(n, true);
        n.connectWithPsk(key);
    }

    function busyWith(n: var): bool {
        return n !== null && JoinRules.busy({
            joining: joining(n),
            attempted: attempt !== null && attempt.name === n.name,
            connecting: n.state === ConnectionState.Connecting
        });
    }

    // Cancel on a row: ends its join, else `nmcli connection down`; no failure either way
    function cancel(n: var): void {
        if (!n)
            return;
        if (joining(n)) {
            cancelJoin();
            return;
        }
        const uuids = Array.from(n.nmSettings ?? []).map(s => s.uuid).filter(u => u !== "");
        if (attempt !== null && attempt.name === n.name) {
            attemptCancelled = true;
            finish(false);
        }
        if (uuids.length === 0 || !nmcliAvailable)
            return;
        downCommand(uuids);
    }

    // One run; a profile that isn't active is no error
    function downCommand(uuids: var): void {
        let command = ["nmcli", "connection", "down"];
        for (const u of uuids)
            command = command.concat(["uuid", u]);
        stopper.command = command;
        stopper.running = true;
    }

    // Ends the running attempt (unless it is on `keep`) and clears the last result
    function endAttempts(keep: var): void {
        if (joinBusy)
            cancelJoin();
        if (attempt !== null && attempt !== keep)
            cancel(attempt);
        clearResult();
    }

    function clearResult(): void {
        failedName = "";
        joinError = "";
    }

    function disconnect(n: var): void {
        if (n && n.connected && !n.stateChanging)
            n.disconnect();
    }

    function forget(n: var): void {
        if (n && n.known && !joining(n))
            n.forget();
    }

    // A retry on the attempt's network goes on with it (a cancel would queue a
    // `connection down` that stops the retry) and keeps its first profiles list
    function begin(n: var, withKey: bool): void {
        const again = attempt !== null && attempt === n;
        endAttempts(n);
        attemptCancelled = false;
        if (!again)
            settingsBefore = Array.from(n.nmSettings);
        attemptWithKey = withKey || again && attemptWithKey;
        attempt = n;
        attemptTimeout.restart();
    }

    // A failed key attempt removes only the profiles it created; a changed key's profile stays
    function finish(ok: bool): void {
        attemptTimeout.stop();
        const n = attempt;
        attempt = null;
        if (ok || !n)
            return;
        if (!attemptCancelled)
            failedName = n.name;
        attemptCancelled = false;
        if (attemptWithKey)
            for (const s of n.nmSettings)
                if (!settingsBefore.includes(s))
                    s.forget();
    }

    function joinMissing(o: var): bool {
        return JoinRules.joinMissing(o);
    }

    // Only what NetworkManager itself needs: SSID of 1-32 bytes, a WPA key, an absolute CA path
    function joinProblem(o: var): string {
        if (byteLength(o.ssid) > 32)
            return "SSID over 32 bytes";
        if (networks.some(n => n.known && n.name === o.ssid))
            return "Saved already: pick it in the list";
        if (o.security === "psk" && pskHint(o.password) !== "")
            return pskHint(o.password);
        if (o.security === "eap") {
            if (!(phase2Methods[o.eap] ?? []).includes(o.phase2))
                return "Inner authentication missing";
            if (o.ca === "file" && o.caPath !== "" && !Paths.expand(o.caPath).startsWith("/"))
                return "Certificate: absolute path";
        }
        return "";
    }

    function newUuid(): string {
        return "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, c => {
            const r = Math.floor(Math.random() * 16);
            return (c === "x" ? r : r & 3 | 8).toString(16);
        });
    }

    // o: { ssid, hidden, security: "open" | "psk" | "eap", password, eap, phase2,
    // identity, anonymousIdentity, ca: "system" | "file" | "none", caPath, domain }.
    // False if it didn't start; the result comes as joinFinished(). The profile is
    // added with autoconnect off (NetworkManager would race `connection up` without
    // secrets), and deleted on failure or cancel: NetworkManager saves secrets before
    // it checks them.
    function join(o: var): bool {
        if (!canJoin || joinMissing(o) || joinProblem(o) !== "")
            return false;
        endAttempts(null);
        joinId++;
        joinName = o.ssid;
        joinKind = o.security;
        joinUuid = newUuid();
        aborted = false;
        abortError = "";

        const add = ["nmcli", "connection", "add", "type", "wifi", "con-name", o.ssid, "ssid", o.ssid, "connection.uuid", joinUuid, "connection.autoconnect", "no"];
        if (o.hidden)
            add.push("wifi.hidden", "yes");
        if (o.security === "psk") {
            add.push("wifi-sec.key-mgmt", "wpa-psk");
        } else if (o.security === "eap") {
            add.push("wifi-sec.key-mgmt", "wpa-eap", "802-1x.eap", o.eap, "802-1x.phase2-auth", o.phase2, "802-1x.identity", o.identity);
            if (o.anonymousIdentity !== "")
                add.push("802-1x.anonymous-identity", o.anonymousIdentity);
            if (o.domain !== "")
                add.push("802-1x.domain-suffix-match", o.domain);
            if (o.ca === "system")
                add.push("802-1x.system-ca-certs", "yes");
            else if (o.ca === "file")
                add.push("802-1x.ca-cert", Paths.expand(o.caPath));
        }

        // For PEAP/TTLS nmcli's agent asks for the identity too, and cancels without it
        const up = ["nmcli", "connection", "up", "uuid", joinUuid];
        if (wifiDevice && wifiDevice.name !== "")
            up.push("ifname", wifiDevice.name);
        if (o.security === "psk") {
            pendingSecrets = `802-11-wireless-security.psk:${Nmcli.passwdValue(o.password)}\n`;
        } else if (o.security === "eap") {
            pendingSecrets = `802-1x.identity:${Nmcli.passwdValue(o.identity)}\n802-1x.password:${Nmcli.passwdValue(o.password)}\n`;
        } else {
            pendingSecrets = "";
        }
        if (pendingSecrets !== "")
            up.push("passwd-file", "/dev/stdin");
        upCommand = up;

        joinBusy = true;
        runStep("add", add);
        return true;
    }

    function cancelJoin(): void {
        abortJoin("");
    }

    function abortJoin(error: string): void {
        if (!joinBusy || aborted)
            return;
        aborted = true;
        abortError = error;
        // NetworkManager goes on activating after nmcli ends
        if (joinStage === "up")
            downCommand([joinUuid]);
        // SIGTERM; the step's exit ends the join
        if (step.running)
            step.running = false;
        else
            endJoin(false, error);
    }

    function runStep(stage: string, command: var): void {
        joinStage = stage;
        stepStarted = false;
        step.command = command;
        step.stdinEnabled = stage === "up" && pendingSecrets !== "";
        step.running = true;
        // `connection up` has nmcli's own 90 s timeout; add and modify may hang on polkit
        if (stage === "up")
            stepTimeout.stop();
        else
            stepTimeout.restart();
    }

    // Queued with Qt.callLater, after the last step's Process sent all its signals
    function nextStep(id: int, stage: string): void {
        if (id !== joinId || !joinBusy || aborted)
            return;
        if (stage === "up")
            runStep("up", upCommand);
        else
            runStep("modify", ["nmcli", "connection", "modify", "uuid", joinUuid, "connection.autoconnect", "yes"]);
    }

    function stepExited(code: int, errors: string): void {
        if (!joinBusy)
            return;
        stepTimeout.stop();
        if (aborted) {
            endJoin(false, abortError);
        } else if (code !== 0) {
            const error = joinErrorText(code, errors);
            console.warn(`network: nmcli connection ${joinStage} failed (${code}): ${error}`);
            endJoin(false, error);
        } else if (joinStage === "add") {
            Qt.callLater(nextStep, joinId, "up");
        } else if (joinStage === "up") {
            Qt.callLater(nextStep, joinId, "modify");
        } else {
            endJoin(true, "");
        }
    }

    function stepFailedToStart(): void {
        if (!joinBusy)
            return;
        if (aborted) {
            endJoin(false, abortError);
            return;
        }
        nmcliAvailable = false;
        endJoin(false, "nmcli not found");
    }

    function endJoin(ok: bool, error: string): void {
        stepTimeout.stop();
        pendingSecrets = "";
        // Even when add failed: it may have written the profile first
        if (!ok && (joinStage !== "add" || stepStarted))
            deleteProfile(joinUuid);
        joinStage = "";
        joinError = error;
        joinBusy = false;
        joinFinished(ok);
    }

    // From the exit code and nmcli's fixed messages (LC_ALL=C); never nmcli's own line
    function joinErrorText(code: int, errors: string): string {
        const common = Nmcli.commonError(code, errors);
        if (common !== "")
            return common;
        if (joinStage === "up") {
            if (code === 3)
                return "Timed out (wrong password?)";
            if (/Wi-Fi network could not be found/.test(errors))
                return "Network not found";
            if (/Secrets were required|802\.1X supplicant/.test(errors))
                return joinKind === "eap" ? "Wrong username or password?" : "Wrong password?";
        }
        return `nmcli failed (exit ${code})`;
    }

    function deleteProfile(uuid: string): void {
        deleteQueue = deleteQueue.concat([uuid]);
        nextDelete();
    }

    function nextDelete(): void {
        if (remover.busy || deleteQueue.length === 0)
            return;
        remover.command = ["nmcli", "connection", "delete", "uuid", deleteQueue[0]];
        deleteQueue = deleteQueue.slice(1);
        remover.run();
    }

    // When the view shows them, from the cached scan list; never the public
    // address: nothing here asks the internet
    function readDetails(): void {
        details = {};
        if (!nmcliAvailable || !wifiDevice || wifiDevice.name === "")
            return;
        addressReader.command = ["nmcli", "-t", "-f", "IP4.ADDRESS", "device", "show", wifiDevice.name];
        linkReader.command = ["nmcli", "-t", "-f", "IN-USE,FREQ,CHAN,RATE", "device", "wifi", "list", "--rescan", "no", "ifname", wifiDevice.name];
        addressReader.running = true;
        linkReader.running = true;
    }

    // `IP4.ADDRESS[1]:192.168.1.23/24` -> { address: "192.168.1.23" }
    function parseAddress(text: string): var {
        const line = text.split("\n").find(l => l.startsWith("IP4.ADDRESS"));
        if (!line)
            return {};
        const address = line.slice(line.indexOf(":") + 1).split("/")[0];
        return address !== "" ? {
            address: address
        } : {};
    }

    // `*:5220 MHz:44:866 Mbit/s` -> { frequency, channel, rate }
    function parseLink(text: string): var {
        const line = text.split("\n").find(l => l.startsWith("*:"));
        if (!line)
            return {};
        const [, freq, chan, rate] = line.split(":").map(v => parseInt(v));
        const out = {};
        if (freq > 0)
            out.frequency = freq;
        if (chan > 0)
            out.channel = chan;
        if (rate > 0)
            out.rate = rate;
        return out;
    }

    function addDetails(part: var): void {
        details = Object.assign({}, details, part);
    }

    function updateScanner(): void {
        const want = scanWanted && wifiEnabled ? wifiDevice : null;
        if (scanning && scanning !== want)
            scanning.scannerEnabled = false;
        if (want)
            want.scannerEnabled = true;
        scanning = want;
    }

    onScanWantedChanged: updateScanner()
    onWifiEnabledChanged: updateScanner()
    onWifiDeviceChanged: updateScanner()

    // Disconnected without Connected first, or connectionFailed (not sent for every failure)
    Connections {
        target: root.attempt

        function onStateChanged(): void {
            if (root.attempt.connected)
                root.finish(true);
            else if (root.disconnected(root.attempt))
                root.finish(false);
        }

        function onConnectionFailed(): void {
            root.finish(false);
        }
    }

    // A refused D-Bus call (polkit) only logs, and SAE can wait forever: give up
    // after NM's DHCP timeout (45 s) plus association
    Timer {
        id: attemptTimeout

        interval: 60000
        onTriggered: root.finish(false)
    }

    Process {
        id: step

        // The linter types a JS object as QVariantMap; the property is a QVariantHash
        // qmllint disable incompatible-type
        environment: ({
                LC_ALL: "C"
            })
        // qmllint enable incompatible-type

        // Secrets on stdin; disabling stdin closes it once written, nmcli reads to EOF
        onStarted: {
            root.stepStarted = true;
            if (root.joinStage === "up" && root.pendingSecrets !== "") {
                step.write(root.pendingSecrets);
                root.pendingSecrets = "";
                step.stdinEnabled = false;
            }
        }
        onExited: code => root.stepExited(code, stepErrors.text)
        // A failed start (nmcli missing) sends no exited()
        onRunningChanged: if (!running && !root.stepStarted)
            root.stepFailedToStart()

        stdout: StdioCollector {}
        stderr: StdioCollector {
            id: stepErrors
        }
    }

    // Deletes failed joins' profiles (with the secret NetworkManager saved)
    Job {
        id: remover

        environment: ({
                LC_ALL: "C"
            })

        // 10: gone already; -1: didn't start. Never logs nmcli's own line.
        onFinished: (code, out, err) => {
            Qt.callLater(root.nextDelete);
            if (code === 0 || code === 10 || code === -1)
                return;
            const kind = Nmcli.commonError(code, err);
            console.warn(`network: nmcli connection delete failed (${code})${kind !== "" ? ": " + kind : ""}`);
        }
    }

    Process {
        id: stopper

        // qmllint disable incompatible-type
        environment: ({
                LC_ALL: "C"
            })
        // qmllint enable incompatible-type

        onExited: code => {
            if (code !== 0 && code !== 10)
                console.warn(`network: nmcli connection down failed (${code})`);
        }
    }

    Process {
        id: addressReader

        // qmllint disable incompatible-type
        environment: ({
                LC_ALL: "C"
            })
        // qmllint enable incompatible-type

        stdout: StdioCollector {
            onStreamFinished: root.addDetails(root.parseAddress(text))
        }
    }

    Process {
        id: linkReader

        // qmllint disable incompatible-type
        environment: ({
                LC_ALL: "C"
            })
        // qmllint enable incompatible-type

        stdout: StdioCollector {
            onStreamFinished: root.addDetails(root.parseLink(text))
        }
    }

    Timer {
        id: stepTimeout

        interval: 90000
        onTriggered: root.abortJoin("Timed out (permission prompt?)")
    }
}

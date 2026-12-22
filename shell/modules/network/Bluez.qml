pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

import Myelin.Bluez

import qs.services

import "BtState.js" as BtState
import "PairKinds.js" as PairKinds

// BlueZ through Quickshell.Bluetooth, and the shell's own pairing agent
// (Myelin.Bluez; the only user of the plugin) while agentWanted. Named Bluez
// because Bluetooth is Quickshell's singleton.
Singleton {
    id: root

    // Quickshell 0.3.2's type info: adapter type unresolvable, models opaque; both work at runtime
    // qmllint disable unresolved-type missing-property
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var allDevices: Bluetooth.devices.values
    // qmllint enable unresolved-type missing-property
    readonly property bool available: adapter !== null
    readonly property bool blocked: adapter ? adapter.state === BluetoothAdapterState.Blocked : false
    readonly property bool enabled: adapter ? adapter.enabled : false
    readonly property bool searching: adapter ? adapter.discovering : false
    // Connected, paired, then by name; discovered devices without a name of their own left out
    readonly property var devices: allDevices.filter(d => d.paired || d.deviceName !== "").sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
    readonly property bool visible: adapter ? adapter.discoverable : false
    // search() made it visible: invisible again when the search ends
    property bool visibleForSearch: false

    // Without the network module's prompts another agent (bluetoothctl, blueman) answers
    readonly property bool agentWanted: Settings.isOn("bluetooth.enable") && Settings.isOn("bluetooth.agent") && Settings.moduleOn("network")
    // "" or "confirm", "passkey", "pin", "displayPasskey", "displayPin", "authorize",
    // "service"; answered with accept(), reject(), submit()
    readonly property string requestKind: agent.kind
    readonly property var requestDevice: agent.kind === "" ? null : allDevices.find(d => d.dbusPath === agent.devicePath) ?? null
    // Else its address (from the D-Bus path)
    readonly property string requestName: requestDevice ? requestDevice.name : agent.devicePath.replace(/^.*\/dev_/, "").replace(/_/g, ":")
    readonly property string requestCode: agent.kind === "displayPin" ? agent.pin : String(agent.passkey).padStart(6, "0")
    readonly property int requestEntered: agent.entered
    readonly property string requestUuid: agent.uuid

    // Paired here: trust and connect once pairing is through
    property BluetoothDevice pairingDevice: null
    // Pairing from its side, accepted: trust once paired
    property BluetoothDevice incomingDevice: null
    // Paired while already connected (link only, no profiles): connect again after it drops
    property BluetoothDevice reconnectDevice: null

    function setEnabled(on: bool): void {
        if (!adapter || on && blocked)
            return;
        if (!on) {
            stopSearch();
            setVisible(false);
        }
        adapter.enabled = on;
    }

    // Discovery, and visible so a phone finds this machine, until searchTimer
    function search(): void {
        if (!adapter || !adapter.enabled)
            return;
        if (!adapter.discovering)
            adapter.discovering = true;
        if (!adapter.discoverable) {
            setVisible(true);
            visibleForSearch = true;
        }
        searchTimer.restart();
    }

    function finishSearch(): void {
        stopSearch();
        setVisible(false);
    }

    function stopSearch(): void {
        searchTimer.stop();
        if (adapter && adapter.discovering)
            adapter.discovering = false;
        if (visibleForSearch)
            setVisible(false);
    }

    // Visible for visibleTimer. BlueZ's DiscoverableTimeout is left alone (it is
    // saved across restarts); the shell turns visibility off itself.
    function setVisible(on: bool): void {
        visibleForSearch = false;
        if (!adapter)
            return;
        if (on)
            visibleTimer.restart();
        else
            visibleTimer.stop();
        if (adapter.discoverable !== on)
            adapter.discoverable = on;
    }

    // Quickshell's `pairing` ends when Pair() times out (25 s), while BlueZ waits
    // up to a minute for the agent. A service request (already paired) doesn't count.
    function isPairing(d: var): bool {
        return d.pairing || agent.kind !== "" && agent.kind !== "service" && agent.devicePath === d.dbusPath;
    }

    function flags(d: var): var {
        return {
            pairing: isPairing(d),
            connecting: d.state === BluetoothDeviceState.Connecting,
            disconnecting: d.state === BluetoothDeviceState.Disconnecting,
            connected: d.connected,
            paired: d.paired
        };
    }

    function busy(d: var): bool {
        return BtState.busy(flags(d));
    }

    function stateText(d: var): string {
        return BtState.stateText(flags(d));
    }

    // Quickshell only logs an error for a connected or busy device, hence the checks
    function connectDevice(d: var): void {
        if (!d.connected && d.state !== BluetoothDeviceState.Connecting)
            d.connect();
    }

    function toggle(d: var): void {
        if (d.connected) {
            if (d.state !== BluetoothDeviceState.Disconnecting)
                d.disconnect();
        } else if (d.paired) {
            connectDevice(d);
        } else if (!isPairing(d)) {
            pairingDevice = d;
            d.pair();
        }
    }

    function cancelPairing(d: var): void {
        if (agent.kind !== "" && agent.devicePath === d.dbusPath)
            agent.reject();
        else if (d.pairing)
            d.cancelPair();
    }

    function forget(d: var): void {
        if (d === pairingDevice)
            pairingDevice = null;
        d.forget();
    }

    // Accepting also trusts the device (once paired), so BlueZ doesn't ask again
    function accept(): void {
        const d = requestDevice;
        if (d && agent.kind === "service")
            d.trusted = true;
        else if (d && (agent.kind === "confirm" || agent.kind === "authorize"))
            noteIncoming(d);
        agent.accept();
    }

    function reject(): void {
        agent.reject();
    }

    // A passkey (up to 6 digits) or PIN (1-16 characters); anything else is ignored
    function submit(text: string): void {
        if (requestDevice)
            noteIncoming(requestDevice);
        agent.submit(text);
    }

    function noteIncoming(d: var): void {
        if (d !== pairingDevice && !d.paired)
            incomingDevice = d;
    }

    // Registered whenever wanted; it registers again when bluetoothd (re)starts
    PairingAgent {
        id: agent

        active: root.agentWanted
        onFinished: (path, ok) => {
            const d = root.pairingDevice;
            if (d && d.dbusPath === path && !d.paired) {
                if (!ok)
                    root.pairingDevice = null;
                else if (!d.pairing)
                    // Pair() already timed out: no failure will be seen, so stop waiting after a while
                    pairingTimer.restart();
            }
            if (!ok && root.incomingDevice && root.incomingDevice.dbusPath === path)
                root.incomingDevice = null;
        }
    }

    // BlueZ never cancels a shown code: it ends when the device is paired
    Connections {
        target: root.requestDevice

        function onPairedChanged(): void {
            if (root.requestDevice.paired && PairKinds.display.includes(root.requestKind))
                agent.dismiss();
        }
    }

    Connections {
        target: root.pairingDevice

        // Pair() failed; while the agent still has a request for the device, it only timed out
        function onPairingChanged(): void {
            const d = root.pairingDevice;
            if (!d.pairing && !d.paired && !root.isPairing(d))
                root.pairingDevice = null;
        }

        function onPairedChanged(): void {
            const d = root.pairingDevice;
            if (!d.paired)
                return;
            root.pairingDevice = null;
            d.trusted = true;
            if (!d.connected) {
                root.connectDevice(d);
            } else {
                root.reconnectDevice = d;
                reconnectTimer.restart();
            }
        }
    }

    Connections {
        target: root.incomingDevice

        function onPairedChanged(): void {
            const d = root.incomingDevice;
            if (!d.paired)
                return;
            root.incomingDevice = null;
            d.trusted = true;
        }
    }

    Connections {
        target: root.reconnectDevice

        function onConnectedChanged(): void {
            const d = root.reconnectDevice;
            if (d.connected)
                return;
            reconnectTimer.stop();
            root.reconnectDevice = null;
            root.connectDevice(d);
        }
    }

    // The link may stay up with its profiles after all: stop waiting
    Timer {
        id: reconnectTimer

        interval: 5000
        onTriggered: root.reconnectDevice = null
    }

    Timer {
        id: pairingTimer

        interval: 30000
        onTriggered: {
            const d = root.pairingDevice;
            if (d && !d.paired && !root.isPairing(d))
                root.pairingDevice = null;
        }
    }

    Timer {
        id: visibleTimer

        interval: 180000
        onTriggered: {
            if (searchTimer.running)
                root.visibleForSearch = true;
            else
                root.setVisible(false);
        }
    }

    // DiscoverableTimeout ran out during a search: visible again until the search ends
    Connections {
        target: root.adapter

        function onDiscoverableChanged(): void {
            if (!root.adapter.discoverable && searchTimer.running && (root.visibleForSearch || visibleTimer.running))
                root.adapter.discoverable = true;
        }
    }

    Timer {
        id: searchTimer

        interval: 60000
        onTriggered: root.stopSearch()
    }
}

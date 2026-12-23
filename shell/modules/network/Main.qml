// The network module's runtime, while it is on: the pairing request's peek
// source (while bluetooth.enable) and the `network` IPC target's pairing functions
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io

import qs.services

Scope {
    // A Bluetooth pairing request (often from the device's side) shows up
    // where it can be answered: with the island closed a pairing peek with
    // its answers, else (and for a code to type) the network view on its
    // Bluetooth part (PairingSource.qml)
    LazyLoader {
        active: Settings.isOn("bluetooth.enable")

        PairingSource {}
    }

    // myelin ipc call network acceptPairing
    // Answers the open Bluetooth pairing request, like the network view does.
    IpcHandler {
        target: "network"

        function acceptPairing(): void {
            Bluez.accept();
        }
        function rejectPairing(): void {
            Bluez.reject();
        }
        function submitPairing(code: string): void {
            Bluez.submit(code);
        }
    }
}

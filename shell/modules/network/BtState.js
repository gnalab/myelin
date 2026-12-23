.pragma library

// A Bluetooth device's state as the view shows it, from flags { pairing, connecting, disconnecting,
// connected, paired } (Bluez.qml maps a Quickshell device, the gallery fixture a world's device)

// No Connect or Disconnect
function busy(s) {
    return s.pairing || s.connecting || s.disconnecting;
}

// Progress, Connected or Paired; "" for a device not paired (the view shows its type there)
function stateText(s) {
    if (s.pairing)
        return "Pairing";
    if (s.connecting)
        return "Connecting";
    if (s.disconnecting)
        return "Disconnecting";
    if (s.connected)
        return "Connected";
    return s.paired ? "Paired" : "";
}

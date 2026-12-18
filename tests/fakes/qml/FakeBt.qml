pragma Singleton

import QtQuick
import Quickshell

// Quickshell.Bluetooth for a copy of a service that reads it (the copy reads
// FakeBt. where it read Bluetooth.): the default adapter and the devices,
// set by the test (QtObjects shaped like BluetoothDevice)
Singleton {
    property QtObject defaultAdapter: QtObject {
        property bool enabled: true
        property bool discovering: false
        property bool discoverable: false
        property int state: 1
    }
    property QtObject devices: QtObject {
        property var values: []
    }
}

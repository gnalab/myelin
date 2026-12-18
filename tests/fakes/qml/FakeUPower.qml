pragma Singleton

import QtQuick
import Quickshell

// UPower for a copy of services/Battery.qml (the copy reads
// FakeUPower.displayDevice for UPower.displayDevice, FakeUPower.discharging
// for UPower.onBattery, `var` for the UPowerDevice property). Start values
// from $FAKE_UPOWER (JSON: discharging, isLaptopBattery, percentage,
// timeToEmpty; each optional), then set by the test.
Singleton {
    readonly property var start: {
        try {
            return JSON.parse(Quickshell.env("FAKE_UPOWER") || "{}");
        } catch (e) {
            return {};
        }
    }
    property bool discharging: start.discharging ?? true
    readonly property QtObject displayDevice: QtObject {
        property bool ready: true
        property bool isPresent: true
        property bool isLaptopBattery: start.isLaptopBattery ?? true
        property real percentage: start.percentage ?? 0.72
        property real timeToEmpty: start.timeToEmpty ?? 11400
        property real timeToFull: 0
    }
}

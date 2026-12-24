pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Services.UPower

import qs.lib
import qs.services.bus
import qs.settings

// UPower's battery for the bar part and the power panel, and the low-battery notice (created at start by
// shell.qml, so the notice runs without either).
Singleton {
    id: root

    // Sums up all batteries; on a desktop no laptop battery, or a UPS. May be handed out before its first
    // query (ready).
    readonly property UPowerDevice battery: UPower.displayDevice
    // A laptop battery, or with bar.battery "always" any present device (never a 0 % for none); "off" hides
    // only the bar's
    readonly property bool present: battery.ready && battery.isPresent && (battery.isLaptopBattery || Settings.values.bar.battery === "always")
    // "auto": a laptop battery only, "always": any present one, "off": none
    readonly property bool hasBattery: present && Settings.values.bar.battery !== "off"
    // 0..1
    readonly property real batteryLevel: present ? battery.percentage : 0
    // On AC rather than "Charging": a charge threshold holds the battery in PendingCharge while plugged in
    readonly property bool charging: present && !UPower.onBattery
    // Seconds, 0 without an estimate
    readonly property real timeToEmpty: present ? battery.timeToEmpty : 0
    readonly property real timeToFull: present ? battery.timeToFull : 0
    // Below battery.low (percent)
    readonly property bool batteryLow: present && UPower.onBattery && batteryLevel * 100 < Settings.values.battery.low

    // Spent when posted, armed again when the charger is plugged in or out. A hot reload makes a new
    // Battery, so a reload while low posts once more.
    property bool noticeDue: true

    // A turn later: UPower's other values of the same update (the estimate) have landed
    onBatteryLowChanged: Qt.callLater(notice)
    onChargingChanged: noticeDue = true

    // A notifications provider coming while the battery is low posts the waiting notice
    Connections {
        target: Bus

        function onNotificationsChanged(): void {
            root.notice();
        }
    }

    // A critical notification once per discharge, when a laptop battery falls below battery.low on battery
    // or the shell starts so; never for a UPS (a power cut, no charger to plug in); only with a provider
    function notice(): void {
        if (!batteryLow || !battery.isLaptopBattery || !noticeDue || Bus.notifications === null)
            return;
        noticeDue = false;
        const left = Format.percent(batteryLevel) + " left" + (timeToEmpty > 0 ? ", about " + Format.duration(timeToEmpty) : "");
        Bus.notify({
            appName: "Battery",
            summary: "Battery low",
            body: left + ". Plug in the charger.",
            urgency: NotificationUrgency.Critical
        });
    }
}

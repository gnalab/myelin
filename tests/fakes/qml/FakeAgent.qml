import QtQuick

// Myelin.Bluez's PairingAgent for a copy of the network module's Bluez.qml
// (the copy has FakeAgent { } where it had PairingAgent { }): its state set by
// the test; accept, reject, submit and dismiss do nothing
QtObject {
    property bool active: false
    property bool registered: false
    property string kind: ""
    property string devicePath: ""
    property int passkey: 0
    property string pin: ""
    property int entered: 0
    property string uuid: ""

    signal finished(string path, bool ok)

    function accept() {
    }
    function reject() {
    }
    function submit(t) {
    }
    function dismiss() {
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services
import qs.theme

// One monitor's lock screen as it was while PAM checked, kept a moment
// after the unlock so it fades out instead of vanishing: an overlay layer
// surface (namespace "myelin-unlock") under the session lock, made when a
// check starts so it is on screen by the time PAM accepts, showing the same
// background and, on the main monitor, the face with the field as it is
// while checking (a still copy of Lock, taken when it is made). Once the
// lock has ended it fades out over lockLeaveFade; LockScreen removes it
// then (at once when the check ends without an unlock). It takes no input
// and no keyboard.
// qmllint disable uncreatable-type
PanelWindow {
    // qmllint enable uncreatable-type
    id: root

    property bool main: false

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "myelin-unlock"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Clicks and the pointer reach the windows below
    mask: Region {}

    // Lock as it was while PAM checked; nothing typed, nothing to say but
    // the check
    QtObject {
        id: still

        property string state: "verifying"
        property bool prompt: true
        property int checking: 0
        property int length: 0
        property bool capsLock: false
        property string message: ""
        property bool messageIsError: false
    }

    LockContent {
        id: content

        anchors.fill: parent
        // qmllint disable missing-property
        output: root.screen ? root.screen.name : ""
        // qmllint enable missing-property
        main: root.main
        source: still
        interactive: false
    }

    NumberAnimation {
        id: fade

        target: content
        property: "opacity"
        to: 0
        duration: Theme.lockLeaveFade
    }

    Connections {
        target: Lock

        function onActiveChanged(): void {
            if (!Lock.active)
                fade.restart();
        }
    }

    Component.onCompleted: {
        still.checking = Lock.checking;
        still.prompt = Lock.prompt;
        still.capsLock = Lock.capsLock;
        if (!Lock.active)
            fade.restart();
    }
}

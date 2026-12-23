pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

import qs.services
import qs.theme

// One monitor's lock screen as it was while PAM checked (a still copy of Lock), kept after the unlock so it
// fades out: an overlay layer surface ("myelin-unlock") under the session lock, made when a check starts so
// it is on screen when PAM accepts. LockScreen makes and removes it. Takes no input.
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

    // Nothing typed, nothing to say but the check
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

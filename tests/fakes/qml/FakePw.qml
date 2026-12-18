pragma Singleton

import QtQuick
import Quickshell

// Quickshell.Services.Pipewire for a copy of a service that reads it (the
// copy reads FakePw. where it read Pipewire., FakePw.linkActive for
// PwLinkState.Active, `var` for PwNode properties): the default sink and
// source, the nodes and link groups, set by the test (QtObjects shaped like
// PwNode, with `ready` and `audio`)
Singleton {
    property var defaultAudioSink: null
    property var defaultAudioSource: null
    // PwLinkState.Active
    readonly property int linkActive: 4
    property var preferredDefaultAudioSink: null
    property QtObject nodes: QtObject {
        property var values: []
    }
    property QtObject linkGroups: QtObject {
        property var values: []
    }
}

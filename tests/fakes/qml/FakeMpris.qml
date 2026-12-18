pragma Singleton

import QtQuick
import Quickshell

// Mpris for a copy of the media module's Media.qml (the copy reads
// FakeMpris.players for Mpris.players, `var` for MprisPlayer properties): a
// model that adds and removes players one by one (an Instantiator over it
// keeps the delegates of players that stay), QtObjects shaped like
// MprisPlayer made by the test
Singleton {
    property ScriptModel players: ScriptModel {
        values: []
    }
}

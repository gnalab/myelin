pragma ComponentBehavior: Bound

import QtQuick

import qs.services

// Gives Bus the microphone in use for the bar's mic glyph while the sound module is on
MicSource {
    id: root

    shown: Audio.micShown
    apps: Audio.recordingApps

    Component.onCompleted: Bus.mic = root
}

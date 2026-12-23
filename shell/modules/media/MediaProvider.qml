pragma ComponentBehavior: Bound

import QtQuick

import qs.services

// Gives Bus whether a media player plays (idle.inhibitWhenPlaying) while the media module is on
MediaSource {
    id: root

    playing: Media.playingPlayer !== null

    Component.onCompleted: Bus.media = root
}

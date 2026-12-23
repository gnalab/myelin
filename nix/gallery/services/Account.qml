pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

// Gallery fixture for services/Account.qml: the world's `user` (name, login, picture)
Singleton {
    readonly property var data: Fixture.world.user ?? {}

    readonly property string login: data.login ?? ""
    readonly property string name: data.name ?? login
    readonly property string picture: data.picture ?? ""
}

import QtQuick
import Quickshell

import qs.services

// WlSessionLock for a copy of lock/LockScreen.qml (its copy writes `wanted:
// wish.locked` for `locked: wish.locked`), beside FakeCtl: locks when
// wanted, secure FakeCtl.secureDelay ms later (-1: never); FakeCtl.end() is
// the compositor ending the lock (as Quickshell 0.3.2 does it:
// secureStateChanged first, `locked` false after it).
Scope {
    id: fake

    property bool wanted: false
    property bool locked: false
    property bool secure: false

    signal lockStateChanged
    signal secureStateChanged

    onWantedChanged: {
        locked = wanted;
        lockStateChanged();
        if (wanted) {
            if (FakeCtl.secureDelay >= 0)
                secureTimer.restart();
        } else {
            secureTimer.stop();
            secure = false;
            secureStateChanged();
        }
    }

    Timer {
        id: secureTimer

        interval: Math.max(1, FakeCtl.secureDelay)
        onTriggered: {
            fake.secure = true;
            fake.secureStateChanged();
        }
    }

    Connections {
        target: FakeCtl

        function onEnded(): void {
            fake.secure = false;
            fake.secureStateChanged();
            fake.locked = false;
        }
        function onSecureNow(): void {
            if (fake.locked && !fake.secure) {
                fake.secure = true;
                fake.secureStateChanged();
            }
        }
    }
}

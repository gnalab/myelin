pragma Singleton

import QtQuick
import Quickshell

// The test's handle on FakeSessionLock: secureDelay after locking (-1: never), end() (the compositor
// ends the lock), secureNow()
Singleton {
    property int secureDelay: 0
    signal ended
    signal secureNow
    function end(): void {
        ended();
    }
}

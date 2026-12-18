pragma Singleton

import QtQuick
import Quickshell

// The test's handle on FakeSessionLock (both in the copy's services/): how
// long after locking the lock turns secure (-1: never), the compositor
// ending the lock (end()), the lock turning secure now (secureNow())
Singleton {
    property int secureDelay: 0
    signal ended
    signal secureNow
    function end(): void {
        ended();
    }
}

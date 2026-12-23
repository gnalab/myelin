// A singleton Qt can't build: the settings check copies only module manifests, so it never compiles it
// (Qt compiles every singleton of an imported folder).
pragma Singleton

import Quickshell

Singleton {
    property NoSuchType broken
}

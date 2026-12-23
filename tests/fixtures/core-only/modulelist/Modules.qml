// Module list of the core alone (the flake checks' coreOnly): no module.
pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.registry

Singleton {
    readonly property list<ModuleSpec> all: []
}

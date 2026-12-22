// The module list of modules-probe: the core alone and the probe.
pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.registry
import qs.modules.probe as M_probe

Singleton {
    readonly property list<ModuleSpec> all: [
        M_probe.Module {}
    ]
}

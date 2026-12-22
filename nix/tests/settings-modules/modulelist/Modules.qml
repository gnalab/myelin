// The module list of settings-modules: the core alone and the probe (the
// settings check loads only this file of modulelist/).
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

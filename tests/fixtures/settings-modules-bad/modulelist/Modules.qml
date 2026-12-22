// The module list of settings-modules-bad: the core alone and the two probes
// (the settings check loads only this file of modulelist/).
pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.registry
import qs.modules.probe as M_probe
import qs.modules.probe_two as M_probe_two

Singleton {
    readonly property list<ModuleSpec> all: [
        M_probe.Module {},
        M_probe_two.Module {}
    ]
}

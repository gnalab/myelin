// The probe's runtime in modules-probe, on with probe.enable.
pragma ComponentBehavior: Bound

import Quickshell

import qs.services
import qs.modules.probe as M_probe

Scope {
    LazyLoader {
        active: Settings.moduleOn("probe")

        M_probe.Main {}
    }
}

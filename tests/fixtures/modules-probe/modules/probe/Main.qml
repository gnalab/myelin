// The probe's runtime (modules-probe): an IPC target answering with its key and bar.right's default
import Quickshell
import Quickshell.Io

import qs.services

Scope {
    IpcHandler {
        target: "probe"

        function ping(): string {
            return Settings.valueAt("probe.answer");
        }

        function right(): string {
            return Settings.defaultAt("bar.right").join(",");
        }
    }
}

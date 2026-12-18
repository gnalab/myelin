// PAM in the test sandbox: a PamContext over the test services (fakes/pam.sh)
// as the test user (fakes/nss.sh): "ok" lets in, "no" refuses.
import QtQuick
import Quickshell
import Quickshell.Services.Pam

import qs.testlib

ShellRoot {
    id: root

    property var result: null

    PamContext {
        id: pam

        configDirectory: Quickshell.env("PAMDIR")
        onCompleted: result => root.result = result
        onError: error => console.warn("pam error:", PamError.toString(error))
    }

    function auth(service: string): var {
        root.result = null;
        pam.config = service;
        t.ok(`${service} starts`, pam.start());
        return t.waitFor(() => root.result !== null, 10000, `${service}'s result`);
    }

    Runner {
        id: t

        prefix: "pam: "
        steps: [() => root.auth("ok"), () => t.check("ok lets in", PamResult.toString(root.result), PamResult.toString(PamResult.Success)), () => root.auth("no"), () => t.check("no refuses", PamResult.toString(root.result), PamResult.toString(PamResult.Failed))]
    }
}

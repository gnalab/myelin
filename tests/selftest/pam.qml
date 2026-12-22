//@ pragma StateDir $BASE/myelin
// PAM in the test sandbox: a PamContext over the test services (fakes/pam.sh)
// as the test user (fakes/nss.sh): "ok" lets in, "no" refuses.
import QtQuick
import Quickshell
import Quickshell.Services.Pam

import qs.testlib

ShellRoot {
    id: root

    // Each service's result, by service (a late one can't count for the
    // next)
    property var results: ({})

    PamContext {
        id: pam

        configDirectory: Quickshell.env("PAMDIR")
        onCompleted: result => {
            const r = Object.assign({}, root.results);
            r[pam.config] = result;
            root.results = r;
        }
        onError: error => console.warn("pam error:", PamError.toString(error))
    }

    function auth(service: string): var {
        pam.config = service;
        t.ok(`${service} starts`, pam.start());
        return t.waitFor(() => root.results[service] !== undefined, 30000, `${service}'s result`);
    }

    function got(service: string): string {
        return PamResult.toString(root.results[service]);
    }

    Runner {
        id: t

        prefix: "pam: "
        steps: [() => root.auth("ok"), () => t.check("ok lets in", root.got("ok"), PamResult.toString(PamResult.Success)), () => t.waitFor(() => !pam.active, 30000, "the first conversation's end"), () => root.auth("no"), () => t.check("no refuses", root.got("no"), PamResult.toString(PamResult.Failed))]
    }
}

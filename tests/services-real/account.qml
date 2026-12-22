//@ pragma StateDir $BASE/myelin
// Account on its own (the real singleton) as the test user: USER=tester,
// whose passwd entry (nss_wrapper, fakes/nss.sh) has the GECOS "Test
// User,,,", and an empty ~/.face.
import QtQuick
import Quickshell

import qs.services
import qs.testlib

ShellRoot {
    Runner {
        id: t

        prefix: "account: "

        steps: [() => t.waitFor(() => Account.name !== Account.login, 10000, "the full name"), () => {
                t.check("login, name and picture", [Account.login, Account.name, Account.picture], ["tester", "Test User", Quickshell.env("HOME") + "/.face"]);
            }]
    }
}

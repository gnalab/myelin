//@ pragma StateDir $BASE/myelin
// The real Account as USER=tester (nss_wrapper GECOS "Test User,,,") with an empty ~/.face.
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

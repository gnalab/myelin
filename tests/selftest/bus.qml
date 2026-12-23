//@ pragma StateDir $BASE/myelin
// A NotificationServer on the private bus owns org.freedesktop.Notifications; the test asks the bus
// for the owner (BUS_CHECK: a command printing it).
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

import qs.testlib

ShellRoot {
    id: root

    property var owner: null

    NotificationServer {}

    Runner {
        id: t

        prefix: "bus: "
        steps: [() => t.hold(300), () => {
                root.owner = t.run(Quickshell.env("BUS_CHECK"));
                return t.waitFor(() => root.owner.done, 10000, "the owner query");
            }, () => t.ok("the shell owns org.freedesktop.Notifications", root.owner.code === 0 && root.owner.out.includes("string \":"), root.owner.out + root.owner.err)]
    }
}

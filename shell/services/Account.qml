pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import qs.lib

// The user the lock screen shows: the login name ($USER), the full name (the
// first field of the GECOS `getent passwd <login>` gives, so users from LDAP
// or systemd-homed have theirs too; else the login) and the picture: AccountsService's for the login, else ~/.face, the first that can
// be read ("" for none). Read once at start, so no lock frame waits for it; a
// missing file is no error.
Singleton {
    id: root

    readonly property string login: Quickshell.env("USER") ?? ""
    readonly property string name: fullName !== "" ? fullName : login
    readonly property string picture: accountsService.found ? accountsService.path : face.found ? face.path : ""

    property string fullName: ""

    // getent's line: name:password:uid:gid:GECOS:home:shell
    function parse(text: string): void {
        const fields = text.split("\n")[0].split(":");
        if (fields.length >= 5 && fields[0] === login)
            fullName = fields[4].split(",")[0].trim();
    }

    // Unknown login or no getent: no full name
    Job {
        command: ["getent", "passwd", root.login]
        onFinished: (code, out) => {
            if (code === 0)
                root.parse(out);
        }
        Component.onCompleted: if (root.login !== "")
            run()
    }

    component Candidate: FileView {
        property bool found: false

        printErrors: false
        onLoaded: found = true
        onLoadFailed: found = false
    }

    Candidate {
        id: accountsService

        path: root.login !== "" ? "/var/lib/AccountsService/icons/" + root.login : ""
    }

    Candidate {
        id: face

        path: (Quickshell.env("HOME") ?? "") !== "" ? Quickshell.env("HOME") + "/.face" : ""
    }
}

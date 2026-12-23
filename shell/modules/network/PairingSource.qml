pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.registry

import "PairKinds.js" as PairKinds

// The open Bluetooth pairing request (Bluez) as a peek source (Main.qml makes one while the module and
// bluetooth.enable are on). A request answerable with a click peeks (PairingPeek) until answered, a
// code shown for typing at most `cap` ms; a code to type here, or any request while the bar or a panel
// is open, opens the network view instead.
PeekSource {
    id: root

    readonly property PeekSpec spec: PeekKinds.byKind("pairing")
    // ms: nothing to answer on such a peek, and BlueZ never ends the request by itself
    readonly property int cap: 60000
    // The peek ran out or was dismissed: not again for this request (the network view still shows it)
    property bool done: false
    readonly property bool waiting: Bluez.requestKind !== "" && !PairKinds.entry.includes(Bluez.requestKind) && !done

    kinds: [spec.kind]
    bestRank: waiting ? Peeks.priorities[spec.rank] : -1
    // Any open request, also one answered in the network view
    holdsIsland: Bluez.requestKind !== ""

    function next(): var {
        return {
            kind: spec.kind,
            data: {},
            duration: PairKinds.display.includes(Bluez.requestKind) ? cap : 0,
            first: -1
        };
    }

    // Ran out or dismissed: not again for this request; else (pushed aside, the island opened over it,
    // a click opened the network view) it comes back once the island is at rest, while the request is open
    onEnded: (kind, data, reason, remaining) => {
        if (reason === "timeout" || reason === "dismissed")
            done = true;
    }

    // The request changed: one answerable on the peek peeks (Peeks.pickLater); with the bar or a panel
    // open the network view opens on it, as for a code to type; an ended one takes its peek with it
    Connections {
        target: Bluez

        function onRequestKindChanged(): void {
            root.done = false;
            const kind = Bluez.requestKind;
            if (kind === "") {
                if (IslandState.mode === "peek" && root.kinds.includes(IslandState.peekKind))
                    IslandState.closeWith("dismissed");
            } else if (!PairKinds.entry.includes(kind) && !Peeks.open) {
                Peeks.pickLater();
            } else {
                IslandState.open(root.spec.opens, false);
            }
        }
    }
}

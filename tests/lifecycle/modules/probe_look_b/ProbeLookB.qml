import QtQuick

import qs.island
import qs.settings

PanelSection {
    id: root

    property int opens: 0
    property int closes: 0

    objectName: "b"
    title: "Probe B"
    pinned: Settings.values.probe_look_b?.pinned ?? true

    onOpened: opens++
    onClosed: closes++

    Text {
        text: "probe b"
    }
}

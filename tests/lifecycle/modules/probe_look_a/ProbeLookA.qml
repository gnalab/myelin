import QtQuick

import qs.island
import qs.services

PanelSection {
    id: root

    property int opens: 0
    property int closes: 0

    objectName: "a"
    title: "Probe A"
    present: Settings.values.probe_look_a?.present ?? true

    onOpened: opens++
    onClosed: closes++

    Text {
        text: "probe a"
    }

    Item {
        implicitHeight: (Settings.values.probe_look_a?.tall ?? false) ? 3000 : 0
    }
}

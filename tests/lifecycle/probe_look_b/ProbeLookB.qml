import QtQuick

import qs.island

PanelSection {
    id: root

    property int opens: 0
    property int closes: 0

    objectName: "b"
    title: "Probe B"
    pinned: true

    onOpened: opens++
    onClosed: closes++

    Text {
        text: "probe b"
    }
}

import QtQuick

import qs.island
import qs.settings

// The probe's bar part (the flake check modules-probe): its key's text
BarPart {
    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    Text {
        id: label

        text: Settings.valueAt("probe.answer")
    }
}

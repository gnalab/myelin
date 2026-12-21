// A section for a panel no view has: refused
import QtQuick
import qs.registry

ModuleSpec {
    name: "sec_unknown"
    sections: SectionSpec {
        panel: "nosuch"
        order: 10
        view: Qt.resolvedUrl("SecUnknown.qml")
    }
}

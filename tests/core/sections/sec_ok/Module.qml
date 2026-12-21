// A good section of look: no problem of its own
import QtQuick
import qs.registry

ModuleSpec {
    name: "sec_ok"
    sections: SectionSpec {
        panel: "look"
        order: 40
        view: Qt.resolvedUrl("SecOk.qml")
    }
}

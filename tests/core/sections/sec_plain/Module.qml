// A section for a core view that is not shared: refused
import QtQuick
import qs.registry

ModuleSpec {
    name: "sec_plain"
    sections: SectionSpec {
        panel: "settings"
        order: 10
        view: Qt.resolvedUrl("SecPlain.qml")
    }
}

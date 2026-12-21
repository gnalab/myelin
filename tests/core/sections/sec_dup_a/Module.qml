// Two sections of look with order 30 (with sec_dup_b): refused
import QtQuick
import qs.registry

ModuleSpec {
    name: "sec_dup_a"
    sections: SectionSpec {
        panel: "look"
        order: 30
        view: Qt.resolvedUrl("SecDupA.qml")
    }
}

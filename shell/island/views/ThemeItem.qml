pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.patterns

// One item of the theme panel's list: a key's row (ThemeRow), the Export section's header (a divider, the
// title and, while matugen is missing, why nothing is exported) or a target's row (ExportRow)
Item {
    id: themeItem

    required property var modelData
    required property int index
    required property var view

    // The key's or the target's row; null for the header
    readonly property var row: modelData.head ? null : loader.item

    implicitHeight: loader.implicitHeight

    Loader {
        id: loader

        width: themeItem.width
        sourceComponent: themeItem.modelData.head ? headView : themeItem.modelData.target ? exportView : keyView
    }

    Component {
        id: keyView

        ThemeRow {
            modelData: themeItem.modelData
            index: themeItem.index
            view: themeItem.view
            hoverSelects: true
            selected: themeItem.index === themeItem.view.selected
        }
    }

    Component {
        id: headView

        ColumnLayout {
            spacing: 0

            Divider {}

            Section {
                title: "Export"
                status: themeItem.view.exportNote
                statusTone: "warn"
            }
        }
    }

    Component {
        id: exportView

        ExportRow {
            target: themeItem.modelData.target
            view: themeItem.view
            key: themeItem.modelData.key
            on: themeItem.view.exportOn(themeItem.modelData.target)
            hoverSelects: true
            selected: themeItem.index === themeItem.view.selected
        }
    }
}

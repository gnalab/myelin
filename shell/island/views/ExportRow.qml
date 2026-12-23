pragma ComponentBehavior: Bound

import QtQuick

import qs.controls
import qs.patterns
import qs.services
import qs.theme

// One target of the theme export: its app over the line the app's config takes (copied by the action), and
// the switch of theme.export.<id>; greyed while matugen is missing
ItemRow {
    id: row

    required property var target
    required property var view

    readonly property string key: "theme.export." + target.id
    readonly property bool on: view.theme.export[target.id] === true
    readonly property string line: view.lineOf(target)
    readonly property string refusal: view.refused?.key === key ? view.refused.text : ""

    clickable: false
    title: Settings.entryOf[key].label
    muted: view.missing !== null
    subtitle: refusal !== "" ? refusal : line
    subtitleMono: refusal === ""
    subtitleColor: refusal !== "" ? Theme.warn : Theme.inkMuted

    trailing: [
        IconButton {
            visible: row.hovered || row.selected
            icon.name: "copy"
            name: "Copy the line"
            onClicked: row.view.copyText(row.line)
        },
        Switch {
            enabled: row.view.missing === null
            checked: row.on
            name: row.title
            onClicked: row.view.change(row.key, !row.on)
        }
    ]
}

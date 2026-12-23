pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

// One theme panel row: the key's label over its path (or why it is greyed, or a refusal), and its control:
// a Segmented (source, mode), a Chip with a Menu (scheme), a level (contrast) or the preset swatches and a
// hex field (accent)
ItemRow {
    id: row

    required property var modelData
    required property int index
    required property var view

    readonly property string key: modelData.key
    readonly property var entry: Settings.entryOf[key]
    readonly property var value: view.theme[key.split(".")[1]]
    readonly property var choices: Settings.rules[key]?.oneOf ?? []
    readonly property bool waiting: !Settings.needsMet(entry.needs)
    readonly property string refusal: view.refused?.key === key ? view.refused.text : ""
    // In the path's place: a refusal, an unmet need, a greyed source
    readonly property string reason: refusal !== "" ? refusal : waiting ? Settings.needsText(entry.needs) : key === "theme.source" ? view.sourceNote : ""

    // The control, set by its component
    property Segmented segments: null
    property Chip choiceChip: null
    property LevelRow level: null
    property Field field: null

    function openChoices(): void {
        choiceChip?.click();
    }

    // The contrast's value or the accent's text, for typing
    function edit(): void {
        if (level)
            level.edit();
        else
            field?.selectAll();
    }

    clickable: false
    // Another row selected (a move key the field passes on, the pointer) takes the keyboard back from the
    // hex field, which commits it
    onSelectedChanged: if (!selected && field?.activeFocus)
        view.forceActiveFocus()
    title: entry.label
    muted: waiting
    subtitle: reason !== "" ? reason : key
    subtitleMono: reason === ""
    subtitleColor: refusal !== "" ? Theme.warn : Theme.inkMuted

    trailing: Loader {
        enabled: !row.waiting
        opacity: row.waiting ? Theme.disabledOpacity : 1
        sourceComponent: row.key === "theme.scheme" ? chipView : row.key === "theme.contrast" ? levelView : row.key === "theme.accent" ? accentView : segmentedView
    }

    Component {
        id: segmentedView

        Segmented {
            id: segments

            Component.onCompleted: row.segments = segments
            model: row.choices.map(c => ({
                        label: row.view.choiceText(row.key, c),
                        enabled: row.view.usable(row.key, c)
                    }))
            current: row.choices.indexOf(row.value)
            onPicked: index => row.view.change(row.key, row.choices[index])
        }
    }

    Component {
        id: chipView

        Chip {
            id: chip

            Component.onCompleted: row.choiceChip = chip
            text: row.view.choiceText(row.key, String(row.value))
            chevron: true
            menuOpen: IslandState.menuAt(chip)
            onOpened: row.view.openChoices(chip, row.key, row.choices.map(c => ({
                        text: row.view.choiceText(row.key, c),
                        value: c
                    })))
        }
    }

    // In percents, like the settings page
    Component {
        id: levelView

        LevelRow {
            id: level

            Component.onCompleted: row.level = level
            Layout.fillWidth: false
            Layout.preferredWidth: Math.round(row.width * Theme.rowDetailShare)
            Layout.leftMargin: 0
            Layout.rightMargin: 0
            Layout.bottomMargin: 0
            form: "list"
            step: row.entry.step
            typing: true
            value: row.value
            onMoved: value => row.view.change(row.key, value)
            onTyped: value => row.view.change(row.key, value)
        }
    }

    // A click on a swatch takes its colour; the field takes a typed one (Enter, leaving, another row
    // selected), Esc puts it back
    Component {
        id: accentView

        RowLayout {
            id: accent

            readonly property string current: String(row.value ?? "")

            spacing: Theme.gap

            Repeater {
                model: row.view.presets

                Item {
                    id: preset

                    required property string modelData
                    readonly property bool chosen: modelData.toLowerCase() === accent.current.toLowerCase()

                    implicitWidth: Theme.swatchSize + 2 * Theme.gapTight
                    implicitHeight: implicitWidth

                    // The colour in use
                    Rectangle {
                        objectName: "chosen"
                        anchors.fill: parent
                        visible: preset.chosen
                        radius: Theme.swatchRadius + Theme.gapTight
                        color: "transparent"
                        border.width: Theme.gapTight
                        border.color: Theme.ink
                    }

                    Swatch {
                        anchors.centerIn: parent
                        color: preset.modelData
                    }

                    TapHandler {
                        onTapped: row.view.change(row.key, preset.modelData)
                    }
                }
            }

            ValueField {
                id: field

                Component.onCompleted: row.field = field
                Layout.preferredWidth: Theme.formLabelWidth
                current: accent.current
                onCommitted: text => row.view.change(row.key, text)
                onAccepted: row.view.forceActiveFocus()
                onCancelled: {
                    row.view.refused = null;
                    row.view.forceActiveFocus();
                }
            }

            Binding {
                target: row.view
                property: "typing"
                value: field.activeFocus
            }
        }
    }
}

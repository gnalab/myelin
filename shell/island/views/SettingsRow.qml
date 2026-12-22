pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets
import "../../services/Match.js" as Match

// One row of the settings page (SettingsView's list delegate): a group, a
// group's Advanced row, or a key with its label, key path (or warn line,
// summary, needs), Reset while overridden, and a control for its kind (or
// its value as text with a copy button when read-only).
ItemRow {
    id: row

    required property var modelData
    required property int index
    required property var view

    readonly property bool isGroup: modelData.kind === "group"
    readonly property bool isFold: modelData.kind === "advanced"
    readonly property bool isHead: isGroup || isFold
    readonly property string key: isHead ? "" : modelData.key
    readonly property bool fileOnly: !isHead && Settings.schema.fileOnly.includes(key)
    readonly property bool asText: !isHead && (view.readOnly || fileOnly)
    readonly property var value: isHead ? undefined : Settings.valueAt(key)
    readonly property var rule: isHead ? ({}) : Settings.rules[key] ?? {}
    readonly property var issue: isHead ? undefined : Settings.issues[key]
    readonly property string refusal: !isHead && view.refused?.key === key ? view.refused.text : ""
    readonly property bool waiting: !isHead && !Settings.needsMet(modelData.needs)
    readonly property bool changedRow: !isHead && view.changed(modelData)
    readonly property int changedCount: isGroup ? modelData.rows.concat(modelData.advanced).filter(r => view.changed(r)).length : isFold ? modelData.rows.filter(r => view.changed(r)).length : 0
    readonly property string titleText: isHead ? modelData.title : view.groupId === "" ? `${modelData.group} · ${modelData.label}` : modelData.label
    readonly property bool summary: modelData.kind === "list"
    readonly property string backTo: isHead ? "" : Settings.holdsIn(Settings.file, key) ? "settings.json's value" : Settings.systemOf(key) !== "" ? "the system settings' value" : "the default"

    readonly property var editor: asText ? null : modelData.kind === "text" ? control.item : modelData.kind === "number" ? numberField(control.item) : null

    function numberField(item: var): var {
        for (const c of item?.children ?? []) {
            const f = c instanceof NumberField ? c : numberField(c);
            if (f)
                return f;
        }
        return null;
    }

    // Focuses a text row's field or a number row's value (Enter, the gallery)
    function edit(): void {
        if (editor && !waiting)
            editor.edit();
    }

    function accept(): void {
        if (editor)
            editor.accept();
    }

    property Chip choiceChip: null

    function openChoices(): bool {
        const chip = choiceChip;
        if (!chip || !chip.visible)
            return false;
        chip.click();
        return true;
    }

    function openMenu(chip: var, entries: var): void {
        IslandState.openMenu({
            anchorItem: chip,
            entries: entries.map(e => Object.assign({
                    checkState: e.value === row.value ? Qt.Checked : Qt.Unchecked
                }, e)),
            onPick: e => row.view.change(row.key, e.value)
        });
    }

    // As tall as the key rows (two lines): the list cuts its half row by one row
    height: isFold ? Theme.rowHeightTall : implicitHeight
    title: titleText
    titleMatches: view.words.length > 0 ? Match.wordRanges(Match.foldMap(titleText), view.words) : []
    muted: waiting
    subtitle: isHead ? "" : refusal !== "" ? refusal : issue ? view.issueText(key, issue) : waiting ? Settings.needsText(modelData.needs) : summary ? view.valueText(modelData) : key
    subtitleMono: !isHead && refusal === "" && !issue && !waiting && !summary
    subtitleColor: refusal !== "" || issue ? Theme.warn : summary && !waiting ? Theme.inkDim : Theme.inkMuted
    subtitleMatches: subtitleMono && view.words.length > 0 ? Match.wordRanges(Match.foldMap(key), view.words) : []
    tag: Rectangle {
        objectName: "changedDot"
        visible: row.changedRow
        implicitWidth: Theme.markSize
        implicitHeight: Theme.markSize
        radius: width / 2
        color: Theme.accentInk
    }
    onClicked: {
        if (isGroup)
            view.openGroup(modelData.id);
        else if (isFold)
            view.foldAdvanced(view.advancedOpen !== modelData.id);
    }

    lead: Item {
        implicitWidth: row.isGroup ? Theme.rowIconSize : 0
        implicitHeight: Theme.rowIconSize

        Icon {
            anchors.centerIn: parent
            visible: row.isGroup
            width: Theme.iconMedium
            height: Theme.iconMedium
            name: row.isGroup ? row.modelData.icon : ""
            color: Theme.inkDim
        }
    }

    trailing: [
        Label {
            objectName: "changedCount"
            visible: row.changedCount > 0
            text: String(row.changedCount)
            role: "secondary"
            tone: "accent"
            fit: "value"
            tabular: true
        },
        Label {
            objectName: "rowCount"
            visible: row.isHead
            text: row.isHead ? String(row.modelData.rows.length) : ""
            role: "secondary"
            color: Theme.inkMuted
            fit: "value"
            tabular: true
        },
        Icon {
            objectName: "chevron"
            visible: row.isHead
            width: Theme.iconSmall
            height: Theme.iconSmall
            name: row.isFold && row.view.advancedOpen === row.modelData.id ? "chevron-down" : "chevron-right"
            color: Theme.inkMuted
        },
        IconButton {
            visible: row.changedRow && !Settings.overridesBroken
            icon.name: "rotate-ccw"
            name: `Back to ${row.backTo}`
            onClicked: row.view.reset(row.modelData)
        },
        Loader {
            id: control

            enabled: !row.waiting
            opacity: row.waiting ? Theme.disabledOpacity : 1
            active: !row.isHead
            sourceComponent: row.asText ? asTextView : row.modelData.kind === "bool" ? switchView : row.modelData.kind === "enum" ? choiceView : row.modelData.kind === "output" ? outputView : row.modelData.kind === "number" ? stepperView : row.modelData.kind === "text" ? fieldView : summaryView
        },
        IconButton {
            visible: row.asText && (row.hovered || row.selected)
            icon.name: "copy"
            name: "Copy as JSON"
            onClicked: row.view.copy(row.modelData)
        }
    ]

    Component {
        id: asTextView

        Item {
            implicitWidth: Math.min(valueLabel.implicitWidth, Math.round(row.width * Theme.rowDetailShare))
            implicitHeight: valueLabel.implicitHeight

            Label {
                id: valueLabel

                width: parent.width
                visible: !row.summary
                text: row.view.valueText(row.modelData)
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
            }
        }
    }

    Component {
        id: switchView

        Switch {
            checked: row.value === true
            name: row.modelData.label
            onClicked: row.view.change(row.key, !row.value)
        }
    }

    // Two to four choices that fit in half the row: a Segmented, else a Chip
    Component {
        id: choiceView

        Item {
            readonly property var choices: row.rule.oneOf ?? []
            readonly property bool segmented: choices.length <= segments.maxSegments && segments.implicitWidth <= row.width / 2
            Component.onCompleted: row.choiceChip = choiceChip

            implicitWidth: segmented ? segments.implicitWidth : choiceChip.implicitWidth
            implicitHeight: segmented ? segments.implicitHeight : choiceChip.implicitHeight

            Segmented {
                id: segments

                anchors.right: parent.right
                visible: parent.segmented
                model: parent.choices.map(c => row.view.choiceText(c))
                current: parent.choices.indexOf(row.value)
                onPicked: index => row.view.change(row.key, parent.choices[index])
            }

            Chip {
                id: choiceChip

                anchors.right: parent.right
                visible: !parent.segmented
                text: row.view.choiceText(String(row.value))
                chevron: true
                menuOpen: IslandState.menuSpec?.anchorItem === choiceChip
                onOpened: row.openMenu(choiceChip, parent.choices.map(c => ({
                            text: row.view.choiceText(c),
                            value: c
                        })))
            }
        }
    }

    // island.output: a Menu of the monitors by name ("" the largest)
    Component {
        id: outputView

        Item {
            Component.onCompleted: row.choiceChip = outputChip
            readonly property var screen: Quickshell.screens.find(s => s.name === row.value) ?? null

            implicitWidth: outputChip.implicitWidth
            implicitHeight: outputChip.implicitHeight

            Chip {
                id: outputChip

                icon.name: "monitor"
                text: row.value === "" ? "Largest monitor" : parent.screen?.model || String(row.value)
                chevron: true
                menuOpen: IslandState.menuSpec?.anchorItem === outputChip
                onOpened: row.openMenu(outputChip, [
                    {
                        text: "Largest monitor",
                        value: ""
                    }
                ].concat(Quickshell.screens.filter(s => s.name !== "").map(s => ({
                            text: s.model || s.name,
                            detail: s.model ? s.name : "",
                            value: s.name
                        }))))
            }
        }
    }

    Component {
        id: stepperView

        Stepper {
            value: Settings.toShown(row.key, row.value ?? 0)
            min: Settings.toShown(row.key, row.rule.min) ?? -Infinity
            max: Settings.toShown(row.key, row.rule.max) ?? Infinity
            step: row.modelData.step
            unit: row.modelData.unit
            onMoved: value => row.view.change(row.key, Settings.fromShown(row.key, value))
        }
    }

    // Enter or leaving sets the text; Esc puts the value back
    Component {
        id: fieldView

        RowLayout {
            id: editor

            readonly property string current: String(row.value ?? "")

            function edit(): void {
                field.selectAll();
            }

            function accept(): void {
                commit();
                row.view.focusSearch();
            }

            function commit(): void {
                if (field.text !== current)
                    row.view.change(row.key, field.text);
            }

            spacing: Theme.gap
            onCurrentChanged: if (!field.activeFocus)
                field.setText(current)

            Swatch {
                visible: row.rule.color === true
                color: Settings.isColor(editor.current) ? editor.current : "transparent"
            }

            Field {
                id: field

                Layout.fillWidth: false
                Layout.preferredWidth: Math.round(row.width * Theme.rowDetailShare)
                boxed: true
                Component.onCompleted: setText(editor.current)
                onAccepted: editor.accept()
                onCancelled: {
                    setText(editor.current);
                    row.view.refused = null;
                    row.view.focusSearch();
                }
                onActiveFocusChanged: if (!activeFocus)
                    editor.commit()
            }
        }
    }

    // A list or a map: Open file, or Copy
    Component {
        id: summaryView

        RowLayout {
            spacing: Theme.gap

            Button {
                visible: row.view.canOpen
                text: "Open file"
                onClicked: row.view.openFile()
            }

            IconButton {
                visible: !row.view.canOpen
                icon.name: "copy"
                name: "Copy as JSON"
                onClicked: row.view.copy(row.modelData)
            }
        }
    }
}

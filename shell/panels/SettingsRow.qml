pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.ui.controls
import qs.island
import qs.ui.patterns
import qs.settings
import qs.theme
import qs.ui.widgets
import "../lib/Match.js" as Match

// One settings-page row: a group (its row count), a group's Advanced row (its count on the second line), or a
// key (label, path or warn line, a Mark and Reset while overridden, a control for its kind, or its value as
// body text with a copy button when read-only), all in the row's end slot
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

    // A text row's field (a colour's in its ColourField)
    readonly property ValueField textField: (control.item as ColourField)?.field ?? (control.item as ValueField)
    readonly property var editor: asText ? null : modelData.kind === "text" ? textField : modelData.kind === "number" ? numberField(control.item) : null

    function numberField(item: var): var {
        for (const c of item?.children ?? []) {
            const f = c instanceof NumberField ? c : numberField(c);
            if (f)
                return f;
        }
        return null;
    }

    // A text row's field or a number row's value (Enter, the gallery)
    function edit(): void {
        if (!editor || waiting)
            return;
        if (editor === textField)
            textField.selectAll();
        else
            editor.edit();
    }

    function accept(): void {
        if (!editor)
            return;
        if (editor === textField) {
            textField.commit();
            view.focusSearch();
        } else {
            editor.accept();
        }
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
        row.view.openChoices(chip, row.key, entries);
    }

    title: titleText
    titleMatches: view.words.length > 0 ? Match.wordRanges(Match.foldMap(titleText), view.words) : []
    muted: waiting
    subtitle: isFold ? (modelData.rows.length === 1 ? "1 setting" : `${modelData.rows.length} settings`) : isGroup ? "" : refusal !== "" ? refusal : issue ? view.issueText(key, issue) : waiting ? Settings.needsText(modelData.needs) : summary ? view.valueText(modelData) : key
    subtitleMono: !isHead && refusal === "" && !issue && !waiting && !summary
    subtitleColor: refusal !== "" || issue ? Theme.warn : summary && !waiting ? Theme.inkDim : Theme.inkMuted
    subtitleMatches: subtitleMono && view.words.length > 0 ? Match.wordRanges(Match.foldMap(key), view.words) : []
    tag: Mark {
        objectName: "changedDot"
        visible: row.changedRow
    }
    onClicked: {
        if (isGroup)
            view.openGroup(modelData.id);
        else if (isFold)
            view.foldAdvanced(view.advancedOpen !== modelData.id);
    }

    glyph: row.isGroup ? row.modelData.icon : ""
    chevron: !isHead ? "" : isFold && view.advancedOpen === modelData.id ? "down" : "right"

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
            visible: row.isGroup
            text: row.isGroup ? String(row.modelData.rows.length) : ""
            role: "secondary"
            tone: "muted"
            fit: "value"
            tabular: true
        },
        IconButton {
            visible: row.changedRow && !Settings.overridesBroken
            icon.name: "rotate-ccw"
            name: `Back to ${row.backTo}`
            onClicked: row.view.reset(row.modelData)
        },
        // A read-only value, as the control would show it (the end slot keeps it to the end share)
        Label {
            objectName: "readOnlyValue"
            visible: row.asText && !row.summary
            text: visible ? row.view.valueText(row.modelData) : ""
            horizontalAlignment: Text.AlignRight
        },
        Loader {
            id: control

            enabled: !row.waiting
            opacity: row.waiting ? Theme.disabledOpacity : 1
            active: !row.isHead && !row.asText
            // An inactive Loader still takes a place, and a gap, in the end slot
            visible: active
            sourceComponent: row.modelData.kind === "bool" ? switchView : row.modelData.kind === "enum" ? choiceView : row.modelData.kind === "output" ? outputView : row.modelData.kind === "number" ? stepperView : row.modelData.kind === "text" ? (row.rule.color === true ? colourView : fieldView) : row.view.canOpen ? openFileView : copyView
        },
        IconButton {
            visible: row.asText && (row.hovered || row.selected)
            icon.name: "copy"
            name: "Copy as JSON"
            onClicked: row.view.copy(row.modelData)
        }
    ]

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
            readonly property Item shown: segmented ? segments : choiceChip
            Component.onCompleted: row.choiceChip = choiceChip

            implicitWidth: shown.implicitWidth
            implicitHeight: shown.implicitHeight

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
                menuOpen: IslandState.menuAt(choiceChip)
                onOpened: row.openMenu(choiceChip, parent.choices.map(c => ({
                            text: row.view.choiceText(c),
                            value: c
                        })))
            }
        }
    }

    // island.output: the monitors by name ("" the largest)
    Component {
        id: outputView

        Chip {
            id: outputChip

            readonly property var screen: Quickshell.screens.find(s => s.name === row.value) ?? null

            Component.onCompleted: row.choiceChip = outputChip
            icon.name: "monitor"
            text: row.value === "" ? "Largest monitor" : outputChip.screen?.model || String(row.value)
            chevron: true
            menuOpen: IslandState.menuAt(outputChip)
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

        ValueField {
            current: String(row.value ?? "")
            onCommitted: text => row.view.change(row.key, text)
            onAccepted: row.view.focusSearch()
            onCancelled: {
                row.view.refused = null;
                row.view.focusSearch();
            }
        }
    }

    // A colour: its swatch before the field
    Component {
        id: colourView

        ColourField {
            id: colour

            current: String(row.value ?? "")
            sample: Settings.isColor(colour.current) ? colour.current : "transparent"
            onCommitted: text => row.view.change(row.key, text)
            onAccepted: row.view.focusSearch()
            onCancelled: {
                row.view.refused = null;
                row.view.focusSearch();
            }
        }
    }

    // A list or a map: Open file, or Copy
    Component {
        id: openFileView

        Button {
            text: "Open file"
            onClicked: row.view.openFile()
        }
    }

    Component {
        id: copyView

        IconButton {
            icon.name: "copy"
            name: "Copy as JSON"
            onClicked: row.view.copy(row.modelData)
        }
    }
}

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

// One row of the settings page (SettingsView, as its list's delegate;
// `view` is the page; design "System" F). A group: its glyph, title, the
// number of its changed rows in the accent while some are, the count of its
// rows and a chevron; a click opens it. A group's Advanced row: "Advanced",
// the same counts of its advanced keys, a chevron (down while open); a
// click opens or closes it. A key: its label ("Group · Label" in
// a search over every group) with a dot after it while overrides.json
// changes it, its key path in the code role under it (a list's summary in
// its place; or the warn line: a refused change, or a value a file got
// wrong; or, greyed with its control while its Key.needs isn't met, what
// it needs), then Reset (quiet) while overrides.json changes it, and one
// control for its kind, or its value as text (read-only, or a key only the
// files set) with the copy button while it is under the pointer or
// selected. A number shows as its Key's shownAs says (Settings.toShown;
// what it sets goes back through Settings.fromShown). A choice is a
// Segmented while it has two to four values that fit in half the row, else
// a Chip with its Menu (IslandState.openMenu, the value in effect checked;
// a pick sets it), as island.output is with the monitors
// (Quickshell.screens; "Largest monitor" for "").
ItemRow {
    id: row

    required property var modelData
    required property int index
    // The SettingsView
    required property var view

    readonly property bool isGroup: modelData.kind === "group"
    // A group's Advanced row
    readonly property bool isFold: modelData.kind === "advanced"
    // A group or the Advanced row: no key of its own
    readonly property bool isHead: isGroup || isFold
    readonly property string key: isHead ? "" : modelData.key
    readonly property bool fileOnly: !isHead && Settings.schema.fileOnly.includes(key)
    // The value as text, no control
    readonly property bool asText: !isHead && (view.readOnly || fileOnly)
    readonly property var value: isHead || modelData.kind === "palette" ? undefined : Settings.valueAt(key)
    readonly property var rule: isHead ? ({}) : Settings.rules[modelData.keys[0]] ?? {}
    readonly property var issue: isHead ? undefined : Settings.issues[key]
    readonly property string refusal: !isHead && view.refused?.key === key ? view.refused.text : ""
    // Its Key's needs aren't met: greyed, what it needs on the second line
    readonly property bool waiting: !isHead && !Settings.needsMet(modelData.needs)
    readonly property bool changedRow: !isHead && view.changed(modelData)
    // A group's changed rows, its advanced ones too; the Advanced row's
    readonly property int changedCount: isGroup ? modelData.rows.concat(modelData.advanced).filter(r => view.changed(r)).length : isFold ? modelData.rows.filter(r => view.changed(r)).length : 0
    readonly property string titleText: isHead ? modelData.title : view.groupId === "" ? `${modelData.group} · ${modelData.label}` : modelData.label
    // A list's summary takes the key path's line
    readonly property bool summary: modelData.kind === "list" || modelData.kind === "palette"
    // The reset button's name: where the value goes back to
    readonly property string backTo: isHead ? "" : Settings.holdsIn(Settings.file, key) ? "settings.json's value" : Settings.systemOf(key) !== "" ? "the system settings' value" : "the default"
    // A number in the unit the page shows it in (Key.shownAs), a limit
    // too (undefined stays so)
    function shown(v: var): var {
        return typeof v === "number" ? Settings.toShown(key, v) : v;
    }

    // The text row's editor (fieldView) or the number's field (the
    // Stepper's NumberField), else null
    readonly property var editor: asText ? null : modelData.kind === "text" ? control.item : modelData.kind === "number" ? numberField(control.item) : null

    // The NumberField under `item`, or null
    function numberField(item: var): var {
        for (const c of item?.children ?? []) {
            const f = c.piece === "NumberField" ? c : numberField(c);
            if (f)
                return f;
        }
        return null;
    }

    // A text row's field, or a number row's value, takes the keyboard
    // (Enter on the row; the gallery's typing)
    function edit(): void {
        if (editor && !waiting)
            editor.edit();
    }

    // A text row's field sets its text (a number's: the typed one), as
    // Enter does
    function accept(): void {
        if (editor)
            editor.accept();
    }

    // The choice's or the monitor's Chip, while the control is one
    property Chip choiceChip: null

    // A choice's Chip opens its Menu: true when this row has one (Enter on
    // the row)
    function openChoices(): bool {
        const chip = choiceChip;
        if (!chip || !chip.visible)
            return false;
        chip.click();
        return true;
    }

    // The Menu of `entries` ({ text, detail, value }) under `chip`, the one
    // holding the value in effect checked; a pick sets it
    function openMenu(chip: var, entries: var): void {
        IslandState.openMenu({
            anchorItem: chip,
            entries: entries.map(e => Object.assign({
                    checkState: e.value === row.value ? Qt.Checked : Qt.Unchecked
                }, e)),
            onPick: e => row.view.change(row.key, e.value)
        });
    }

    // The Advanced row as tall as the keys' rows (two lines) around it: the
    // list cuts its half row by one row height
    height: isFold ? Theme.rowHeightTall : implicitHeight
    title: titleText
    titleMatches: view.words.length > 0 ? Match.wordRanges(Match.foldMap(titleText), view.words) : []
    muted: waiting
    subtitle: isHead ? "" : refusal !== "" ? refusal : issue ? view.issueText(key, issue) : waiting ? Settings.needsText(modelData.needs) : summary ? view.valueText(modelData) : key
    subtitleMono: !isHead && refusal === "" && !issue && !waiting && !summary
    subtitleColor: refusal !== "" || issue ? Theme.warn : summary && !waiting ? Theme.inkDim : Theme.inkMuted
    subtitleMatches: subtitleMono && view.words.length > 0 ? Match.wordRanges(Match.foldMap(key), view.words) : []
    // Changed in overrides.json: a dot after the label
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

    // A group's icon; a key's row has none (no width)
    lead: Item {
        implicitWidth: row.isGroup ? Theme.rowIconSize : 0
        implicitHeight: Theme.rowIconSize

        Icon {
            anchors.centerIn: parent
            visible: row.isGroup
            width: Theme.iconMedium
            height: Theme.iconMedium
            path: row.isGroup ? Icons[row.modelData.icon] ?? "" : ""
            color: Theme.inkDim
        }
    }

    trailing: [
        // How many of its rows are changed, then how many it has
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
            path: row.isFold && row.view.advancedOpen === row.modelData.id ? Icons.chevronDown : Icons.chevronRight
            color: Theme.inkMuted
        },
        IconButton {
            visible: row.changedRow && !Settings.overridesBroken
            icon: Icons.rotateCcw
            name: `Back to ${row.backTo}`
            onClicked: row.view.reset(row.modelData)
        },
        Loader {
            id: control

            // Greyed and still while its needs aren't met
            enabled: !row.waiting
            opacity: row.waiting ? Theme.disabledOpacity : 1
            active: !row.isHead
            sourceComponent: row.asText ? asTextView : row.modelData.kind === "bool" ? switchView : row.modelData.kind === "enum" ? choiceView : row.modelData.kind === "output" ? outputView : row.modelData.kind === "number" ? stepperView : row.modelData.kind === "text" ? fieldView : summaryView
        },
        IconButton {
            visible: row.asText && (row.hovered || row.selected)
            icon: Icons.copy
            name: "Copy as JSON"
            onClicked: row.view.copy(row.modelData)
        }
    ]

    Component {
        id: asTextView

        // Elided past Theme.rowDetailShare of the row
        Item {
            implicitWidth: Math.min(valueLabel.implicitWidth, Math.round(row.width * Theme.rowDetailShare))
            implicitHeight: valueLabel.implicitHeight

            Label {
                id: valueLabel

                width: parent.width
                // A list's summary is on the second line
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
            onToggled: row.view.change(row.key, !row.value)
        }
    }

    // Two to four choices that fit in half the row: a Segmented; else a
    // Chip with the value, opening a Menu of them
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

    // island.output: the monitor that carries the island, a Menu of the
    // monitors by name ("" the largest; one without a name can't be named)
    Component {
        id: outputView

        Item {
            Component.onCompleted: row.choiceChip = outputChip
            readonly property var screen: Quickshell.screens.find(s => s.name === row.value) ?? null

            implicitWidth: outputChip.implicitWidth
            implicitHeight: outputChip.implicitHeight

            Chip {
                id: outputChip

                icon: Icons.monitor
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
            value: row.shown(row.value ?? 0)
            min: row.shown(row.rule.min) ?? -Infinity
            max: row.shown(row.rule.max) ?? Infinity
            step: row.modelData.step
            unit: row.modelData.unit
            onMoved: value => row.view.change(row.key, Settings.fromShown(row.key, value))
        }
    }

    // Enter or leaving it sets the text; Esc puts the value back. A colour
    // has its swatch before it.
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

    // A list or a map (and the palette; its summary on the second line):
    // Open file, or Copy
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
                icon: Icons.copy
                name: "Copy as JSON"
                onClicked: row.view.copy(row.modelData)
            }
        }
    }
}

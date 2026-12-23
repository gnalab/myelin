pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import Quickshell.Widgets

import qs.controls
import qs.lib
import qs.theme
import qs.widgets

// A level: icon, slider and value. `form` "main" (icon on the lead column, optional title) or "list" (title
// at Theme.levelTitleShare so sliders line up). `toggles`: the icon mutes. `iconsShown` false hides icons
// (the software renderer draws them past a clip). `steps`: a Segmented of level names; a pick emits
// index / (count - 1). `text`: a status line in the slider's place; `textFit`/`valueFit` pick which half
// drops when both don't fit. `typing`: the percent takes typing, Enter emits `typed`. A row: one row high,
// content inset by rowPadding, the width from its parent.
T.Control {
    id: root

    property string form: "main"
    property string title: ""
    property string subtitle: ""
    property string icon: ""
    property string picture: ""
    property string glyph: ""
    property bool iconsShown: true
    property bool toggles: false
    property string toggleName: ""
    property real value: 0
    property real to: 1
    property bool tick: false
    property bool muted: false
    property bool animated: false
    property var steps: []
    property string valueText: muted ? "Muted" : Format.percent(value)
    property string text: ""
    property string textFit: "name"
    property string valueFit: "name"
    property alias step: slider.step
    property bool typing: false
    readonly property NumberField field: valueField

    readonly property bool listForm: form === "list"
    readonly property bool stepped: steps.length > 1
    readonly property Item control: text !== "" ? null : stepped ? segmented : slider
    readonly property bool hasLead: picture !== "" || glyph !== ""
    // A status line whose label doesn't fit beside its name: the label drops
    readonly property bool labelDrops: text !== "" && (textFit === "label" || valueFit === "label") && Math.ceil(line.implicitWidth) + Math.ceil(valueLabel.implicitWidth) + row.spacing > row.width - (iconBox.visible ? iconBox.implicitWidth + row.spacing : 0)

    signal moved(value: real)
    signal toggled
    signal typed(value: real)

    // The value selected for typing (with `typing`, while it shows)
    function edit(): void {
        if (valueField.visible)
            valueField.edit();
    }

    component Line: Label {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        font.pixelSize: Theme.smallFontSize
    }

    Layout.fillWidth: true
    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: Math.max(Theme.rowHeight, implicitContentHeight + topPadding + bottomPadding)
    horizontalPadding: Theme.rowPadding

    contentItem: ColumnLayout {
        spacing: Theme.gapTight

        Line {
            visible: root.title !== "" && !root.listForm
            text: root.title
            color: Theme.inkDim
        }

        Line {
            visible: root.subtitle !== "" && !root.listForm
            text: root.subtitle
            color: Theme.inkMuted
        }

        RowLayout {
            id: row

            Layout.fillWidth: true
            spacing: Theme.rowPadding

            Item {
                id: iconBox

                visible: root.hasLead || root.icon !== "" && !root.toggles
                opacity: root.iconsShown ? 1 : 0
                implicitWidth: Theme.rowIconSize
                implicitHeight: Theme.iconButtonSize

                IconImage {
                    anchors.centerIn: parent
                    visible: root.picture !== ""
                    implicitSize: Theme.rowIconSize
                    source: root.picture
                    asynchronous: true
                    opacity: root.muted ? Theme.disabledOpacity : 1
                }

                Icon {
                    anchors.centerIn: parent
                    visible: root.picture === ""
                    width: Theme.iconMedium
                    height: Theme.iconMedium
                    name: root.glyph || root.icon || "x"
                    color: root.muted ? Theme.inkMuted : Theme.inkDim
                }
            }

            // Beside a slider its share of the room left, beside steps all of it. A hidden row takes none: a share
            // of its own width would loop
            Label {
                Layout.fillWidth: root.stepped
                Layout.preferredWidth: root.stepped || !root.visible ? -1 : Math.max(0, root.availableWidth - (iconBox.visible ? iconBox.implicitWidth + row.spacing : 0) - (button.visible ? button.implicitWidth + row.spacing : 0) - valueLabel.Layout.preferredWidth - 2 * row.spacing) * Theme.levelTitleShare
                visible: root.listForm && root.title !== ""
                text: root.title
                textFormat: Text.PlainText
                color: root.muted ? Theme.inkMuted : Theme.ink
            }

            // Mute: right before the slider; centred on the lead column in a row with no lead or inline title
            IconButton {
                id: button

                readonly property bool leads: !iconBox.visible && !(root.listForm && root.title !== "")
                readonly property int overhang: implicitWidth - Theme.rowIconSize

                Layout.leftMargin: leads ? -Math.floor(overhang / 2) : 0
                Layout.rightMargin: leads ? -Math.ceil(overhang / 2) : 0
                visible: root.toggles
                opacity: root.iconsShown ? 1 : 0
                icon.name: root.icon
                name: root.toggleName
                onClicked: root.toggled()
            }

            Label {
                id: line

                Layout.fillWidth: true
                visible: root.text !== "" && !(root.labelDrops && root.textFit === "label")
                text: root.text
                textFormat: Text.PlainText
                fit: root.textFit
                font.pixelSize: Theme.smallFontSize
            }

            Slider {
                id: slider

                objectName: "slider"
                Layout.fillWidth: true
                visible: root.text === "" && !root.stepped
                level: root.value
                to: root.to
                tick: root.tick
                muted: root.muted
                animated: root.animated
                // In whole percents
                onMoved: root.moved(Math.round(value * 100) / 100)
            }

            Segmented {
                id: segmented

                visible: root.stepped
                model: root.steps
                current: Math.round(Math.max(0, Math.min(1, root.value)) * (root.steps.length - 1))
                onPicked: index => root.moved(index / (root.steps.length - 1))
            }

            // Room from the widest value ("Muted"), so the slider holds still; with `text` what the text leaves,
            // at least half the row (all of it when the text dropped)
            Label {
                id: valueLabel

                Layout.fillWidth: root.text !== "" && !line.visible
                Layout.preferredWidth: Math.max(implicitWidth, widest.advanceWidth)
                Layout.maximumWidth: root.text !== "" && line.visible ? Math.max(row.width / 2, row.width - Math.ceil(line.implicitWidth) - iconBox.implicitWidth - 2 * row.spacing) : Infinity
                visible: !root.stepped && !(root.labelDrops && root.valueFit === "label") && !valueField.visible
                horizontalAlignment: root.text !== "" && !line.visible ? Text.AlignLeft : Text.AlignRight
                text: root.valueText
                fit: root.text !== "" ? root.valueFit : "value"
                role: "secondary"
                tabular: true

                TextMetrics {
                    id: widest

                    font.family: Theme.font
                    font.pixelSize: Theme.smallFontSize
                    font.features: Theme.tabularDigits
                    text: "Muted"
                }
            }

            NumberField {
                id: valueField

                Layout.preferredWidth: Math.max(implicitWidth, valueLabel.Layout.preferredWidth)
                visible: root.typing && !root.stepped && root.text === "" && root.valueText === Format.percent(root.value)
                value: Math.round(root.value * 100)
                min: 0
                max: Math.round(root.to * 100)
                unit: "%"
                onTyped: value => root.typed(value / 100)
            }
        }

        Line {
            Layout.leftMargin: iconBox.visible ? iconBox.implicitWidth + row.spacing : 0
            visible: root.subtitle !== "" && root.listForm
            text: root.subtitle
            color: Theme.inkMuted
        }
    }
}

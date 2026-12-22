pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.controls
import qs.lib
import qs.theme
import qs.widgets

// A level: an icon, a slider and the value ("62%", or "Muted"). Two forms,
// by where the level sits (`form`):
//   "main"  the only level of its kind, or the one a list sits under (the
//           volume): the icon on the lead column, the slider from the text
//           column, the value; an optional title (and a dimmer subtitle)
//           above
//   "list"  an item under a main level, or one of peers (an app, a screen):
//           the lead (`picture`, else `glyph`) on the lead column, the title
//           (Theme.levelTitleShare of the row, so the sliders of a list line
//           up), the icon, the slider, the value; the subtitle under the
//           slider, from the title's edge
// The icon slot is the row's one toggle: with `toggles` the icon (a Lucide
// name) is a button that emits `toggled` (mute); else a plain icon. The
// row itself never lights: only its button and its slider do, under the
// pointer. The lead is dimmed while `muted`. `to`, `tick` and `step` go to
// the slider (a level that can pass 100 %, its mark at 100 %; the wheel's
// and the Left and Right keys' step). `iconsShown` false hides the icon,
// picture or button (a row cut by its list's edge past its middle: the
// software renderer draws icons past a list's clip).
// `animated`: a new value moves the slider's fill over a moment (a level
// peek's repeat keys).
// `steps`: a level with a few steps only (a keyboard light), their names
// from the lowest up: a segmented control in place of the slider and the
// value; a pick emits `moved` with its step's level (index / (count - 1)).
// With `text` a line of text takes the slider's place, valueText then says
// what goes with it (a status peek: "WH-1000XM4", "now playing here");
// `textFit` and `valueFit` say which of the two is a name and which a label
// (Label's fits): a label drops when the two don't fit side by side, and
// the name takes the room. Both names (the default): the value takes what
// the text leaves, half the row at least, and elides past it.
// `control`: the slider or the steps (null with `text`), for a view that
// moves the keyboard focus between rows.
// `typing`: the value takes typing (design "General rules" F): a
// NumberField in whole percents, the % beside it, in the value's place; a
// click on it, or edit() (a view's Enter on the row), selects it for typing,
// and Enter emits `typed` with the level (the percent / 100, within 0 and
// `to`). Only while the value is the percent: not while `valueText` says
// something else ("Muted", "—"), nor with `steps` or `text`. `field`: the
// NumberField.
//
// `titleInline` is the list form under its old name, kept for the views
// that still set it.
ColumnLayout {
    id: root

    property string form: titleInline ? "list" : "main"
    property bool titleInline: false
    property string title: ""
    property string subtitle: ""
    // A Lucide name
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

    // Title, subtitle: small, dim, elided
    component Line: Label {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        font.pixelSize: Theme.smallFontSize
    }

    Layout.fillWidth: true
    // Inset like an ItemRow's content, so it lines up with Section labels and
    // other rows; the bottom margin keeps the next row's title off the slider
    Layout.leftMargin: Theme.rowPadding
    Layout.rightMargin: Theme.rowPadding
    Layout.bottomMargin: Theme.rowGap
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

        // The lead column (as wide as an ItemRow's), so plain and toggling
        // rows line up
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

        // Beside a slider its share of what the icon, the button and the
        // value leave; beside steps all that they leave. A hidden row isn't
        // sized by its layout (its width is its implicit width), so it takes
        // none: the share of its own width would loop
        Label {
            Layout.fillWidth: root.stepped
            Layout.preferredWidth: root.stepped || !root.visible ? -1 : Math.max(0, root.width - (iconBox.visible ? iconBox.implicitWidth + row.spacing : 0) - (button.visible ? button.implicitWidth + row.spacing : 0) - valueLabel.Layout.preferredWidth - 2 * row.spacing) * Theme.levelTitleShare
            visible: root.listForm && root.title !== ""
            text: root.title
            textFormat: Text.PlainText
            color: root.muted ? Theme.inkMuted : Theme.ink
        }

        // Mute: right before the slider, after the lead and the inline title
        // where there are any; first, on the lead column (centred on it, a
        // button being wider than the column), in a row with neither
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

        // The value: what it shows comes only from valueText, its room only
        // from the widest value ("Muted"), the field's (`typing`) too.
        // With `text` it is the status line's other half: it takes what the
        // text leaves, at least half the row, and elides past it (or, the
        // text a dropped label, all of the row)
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

            // The value's room doesn't change with it, so the slider holds
            // still (with tabular digits "100%" is narrower than "Muted")
            TextMetrics {
                id: widest

                font.family: Theme.font
                font.pixelSize: Theme.smallFontSize
                font.features: Theme.tabularDigits
                text: "Muted"
            }
        }

        // The value while it takes typing, in the value's room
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

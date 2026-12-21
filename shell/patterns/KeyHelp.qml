pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// A panel's key help: its keys under a "Keys" label, one line each
// (Theme.headerHeight), the keys in the code role (inkDim) in a column as
// wide as the widest, what they do after them in the body role. `rows`:
// [{ keys, text }], or { title } for a heading over the rows after it (a
// section header: a shared panel's sections), made by the panel
// (PanelView.helpRows). Shown while `open`; the panel hides its body
// meanwhile and passes its keys through keys() first: F1 opens it, so does
// `?` where the panel says it types nothing (an empty search); while open
// any key closes it.
Section {
    id: root

    override readonly property string piece: "KeyHelp"

    property var rows: []
    property bool open: false
    readonly property list<int> modifierKeys: [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R]

    // A key of the panel's field, before the field acts on it; true when it
    // was the help's: F1 (or `?` with `questionOpens`) opening it, or any key
    // closing it, except a printable character without Ctrl or Alt: that one
    // closes it and goes on into the field as typing. Delete ("\x7f"), Esc,
    // the arrows and chords only close it, so nothing acts on the hidden rows.
    // A modifier pressed alone (the start of a chord, or Shift for `?`)
    // leaves it as it is.
    function keys(event: var, questionOpens: bool): bool {
        if (modifierKeys.includes(event.key))
            return false;
        const ask = event.key === Qt.Key_F1 || questionOpens && event.text === "?";
        if (open) {
            open = false;
            const types = event.text >= " " && event.text !== "\x7f" && (event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) === 0;
            return ask || !types;
        }
        if (ask)
            open = true;
        return ask;
    }

    readonly property int keysWidth: Math.ceil(rows.reduce((w, r) => Math.max(w, metrics.advanceWidth(r.keys ?? "")), 0))

    visible: open
    first: true
    title: "Keys"

    // The code role's font, measured for the keys' column
    Label {
        id: codeFont

        visible: false
        role: "code"
    }

    FontMetrics {
        id: metrics

        font: codeFont.font
    }

    Repeater {
        model: root.rows

        delegate: ColumnLayout {
            id: line

            required property var modelData
            readonly property bool heading: (modelData.title ?? "") !== ""

            Layout.fillWidth: true
            spacing: 0

            Section {
                visible: line.heading
                title: line.modelData.title ?? ""
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.headerHeight
                Layout.leftMargin: Theme.rowPadding
                Layout.rightMargin: Theme.rowPadding
                visible: !line.heading
                spacing: Theme.gapLarge

                Label {
                    Layout.preferredWidth: root.keysWidth
                    text: line.modelData.keys ?? ""
                    textFormat: Text.PlainText
                    role: "code"
                    color: Theme.inkDim
                }

                Label {
                    Layout.fillWidth: true
                    text: line.modelData.text ?? ""
                    textFormat: Text.PlainText
                }
            }
        }
    }
}

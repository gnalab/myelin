pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// A panel's key help: `rows` of { keys, text } or { title }, from PanelView.helpRows, shown while `open`
// (the panel hides its body meanwhile). The panel passes its keys through keys() first.
Section {
    id: root

    property var rows: []
    property bool open: false
    // While open any key only closes it (a view that types nothing)
    property bool closesOnly: false
    readonly property list<int> modifierKeys: [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R]

    // True when the key was the help's: F1 (or `?` with `questionOpens`) opens it; while open any key
    // closes it, and a printable character without Ctrl or Alt also goes on into the field (not with
    // `closesOnly`: the help takes every key while open). A modifier alone leaves it as it is.
    function keys(event: var, questionOpens: bool): bool {
        if (modifierKeys.includes(event.key))
            return open && closesOnly;
        const ask = event.key === Qt.Key_F1 || questionOpens && event.text === "?";
        if (open) {
            open = false;
            if (closesOnly)
                return true;
            const types = event.text >= " " && event.text !== "\x7f" && (event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) === 0;
            return ask || !types;
        }
        if (ask)
            open = true;
        return ask;
    }

    readonly property int keysWidth: Math.ceil(rows.reduce((w, r) => Math.max(w, metrics.advanceWidth(r.keys ?? "")), 0))

    visible: open
    title: "Keys"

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

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import qs.theme
import qs.widgets

// A text field: an optional leading glyph, the text with a muted placeholder, an optional muted `note`
// on the right, with `password` an eye button (hidden again when the field hides), and the `trailing`
// items at the end. Two forms:
// - `underline`: the search line over a list, on the rows' grid (glyph in the lead column, text on the
//   text column, a hairline under it). `backTo`: a quiet back button in the glyph's place, then that
//   name and a "/" before the text; the button goes `back`.
// - `boxed`: a form's field, its border in the accent while it takes typing. `browse` adds a Browse
//   button beside it that emits `browseClicked`.
// Enter emits `accepted`, Esc `cancelled`. With `listKeys` (a search field over a list): Up/Down,
// Ctrl+P/Ctrl+N, Ctrl+K/Ctrl+J and Shift+Tab/Tab emit `moved` (`wraps` only for Up/Down; Ctrl+K does not
// delete to the end of the text, as TextInput's default does), PageUp/PageDown `paged`, Shift+Enter
// `shiftAccepted`; at the end of the text (nothing selected) Right is `forward` and Delete `deleteItem`;
// at the start Left is `back` with `backOnLeft`, Backspace on an empty field `back` with `backOnEmpty`.
// `keyFilter` sees every key first. Without `listKeys` Tab moves the focus as usual. Ctrl+Tab and
// Ctrl+Shift+Tab pass unhandled (the island steps between panels with them). forceActiveFocus() puts
// the focus in the text.
FocusScope {
    id: root

    property alias text: input.text
    property alias readOnly: input.readOnly
    property alias maximumLength: input.maximumLength
    property string placeholder: ""
    // A Lucide name, drawn before the text; "" for none
    property string glyph: ""
    // The glyph in the accent (the launcher's calculator and command modes)
    property bool glyphLit: false
    // Right of the text, in inkMuted; "" for none
    property string note: ""
    // Items at the row's end (a control)
    property alias trailing: trailingSlot.data
    // Where the list came from, shown with a back button in the glyph's place; "" for none
    property string backTo: ""
    property bool browse: false
    property bool password: false
    property bool underline: false
    property bool boxed: false
    property bool listKeys: false
    // Left at the start of the text goes back (a sub-list is open)
    property bool backOnLeft: false
    // Backspace on an empty field goes back (a sub-list or a mode is open)
    property bool backOnEmpty: false
    // function(event): true when the panel took the key; runs before the keys above
    property var keyFilter: null
    // The password is shown in clear (the eye button)
    property bool revealed: false

    signal moved(delta: int, wraps: bool)
    signal paged(delta: int)
    signal accepted
    signal shiftAccepted
    signal cancelled
    signal forward
    signal back
    signal deleteItem
    signal browseClicked

    // Replaces the text, cursor at its end (the launcher's mode switch)
    function setText(t: string): void {
        input.text = t;
        input.cursorPosition = input.length;
    }

    function reset(): void {
        input.text = "";
        input.forceActiveFocus();
    }

    // Focus with the whole text selected, so typing replaces it (a refused password)
    function selectAll(): void {
        input.forceActiveFocus();
        input.selectAll();
    }

    // Keys are handled before the field's own: its accepted() would fire on Shift+Enter too, and with
    // listKeys Tab must not move the focus away
    function press(event: var): void {
        const ctrl = event.modifiers & Qt.ControlModifier;
        const shift = event.modifiers & Qt.ShiftModifier;
        if (ctrl && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
            event.accepted = false;
            return;
        }
        event.accepted = true;
        if (keyFilter && keyFilter(event))
            return;
        if (event.key === Qt.Key_Escape)
            cancelled();
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            listKeys && shift ? shiftAccepted() : accepted();
        else if (!listKeys)
            event.accepted = false;
        else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || ctrl && (event.key === Qt.Key_P || event.key === Qt.Key_K))
            moved(-1, event.key === Qt.Key_Up);
        else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || ctrl && (event.key === Qt.Key_N || event.key === Qt.Key_J))
            moved(1, event.key === Qt.Key_Down);
        else if (event.key === Qt.Key_PageUp)
            paged(-1);
        else if (event.key === Qt.Key_PageDown)
            paged(1);
        else if (event.key === Qt.Key_Right && !shift && input.cursorPosition === input.length && input.selectedText === "")
            forward();
        else if (event.key === Qt.Key_Delete && !(event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier | Qt.AltModifier)) && input.cursorPosition === input.length && input.selectedText === "")
            deleteItem();
        else if (event.key === Qt.Key_Left && !shift && backOnLeft && input.cursorPosition === 0 && input.selectedText === "")
            back();
        else if (event.key === Qt.Key_Backspace && backOnEmpty && input.length === 0)
            back();
        else
            event.accepted = false;
    }

    Layout.fillWidth: true
    implicitWidth: row.implicitWidth
    implicitHeight: underline ? Theme.rowHeight : boxed ? Theme.formHeight : row.implicitHeight

    onVisibleChanged: if (!visible)
        revealed = false

    // The box (boxed), Browse's room left beside it
    Rectangle {
        id: box

        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: root.browse ? browseButton.left : parent.right
        anchors.rightMargin: root.browse ? Theme.gap : 0
        visible: root.boxed
        radius: Theme.controlRadius
        color: Theme.fillSubtle
        border.width: 1
        border.color: input.activeFocus && !input.readOnly ? Theme.accent : Theme.border
    }

    Button {
        id: browseButton

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: root.browse
        size: "form"
        text: "Browse"
        onClicked: root.browseClicked()
    }

    RowLayout {
        id: row

        anchors.left: box.left
        anchors.right: box.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: root.underline || root.boxed ? Theme.rowPadding : 0
        anchors.rightMargin: root.underline ? Theme.rowPadding : root.boxed ? Theme.gapTight : 0
        spacing: Theme.rowPadding

        // The lead column: the glyph, or the way back
        Item {
            visible: root.glyph !== "" || root.backTo !== ""
            implicitWidth: Theme.rowIconSize
            implicitHeight: Theme.controlHeight

            Icon {
                anchors.centerIn: parent
                visible: root.backTo === ""
                width: Theme.iconMedium
                height: Theme.iconMedium
                name: root.glyph !== "" ? root.glyph : "search"
                color: root.glyphLit ? Theme.accentInk : Theme.inkDim
            }

            IconButton {
                anchors.centerIn: parent
                visible: root.backTo !== ""
                icon.name: "chevron-left"
                name: "Back to " + root.backTo
                onClicked: root.back()
            }
        }

        // Where the list came from, then a "/" before the text
        Label {
            Layout.maximumWidth: Math.round(row.width / 2)
            visible: root.backTo !== ""
            text: root.backTo
            role: "title"
            font.weight: Font.Bold
        }

        Label {
            visible: root.backTo !== ""
            text: "/"
            role: "title"
            color: Theme.inkMuted
        }

        T.TextField {
            id: input

            Layout.fillWidth: true
            padding: 0
            // T.TextField takes no size from its text: without these it is 0 tall and draws nothing
            implicitWidth: contentWidth + leftPadding + rightPadding
            implicitHeight: contentHeight + topPadding + bottomPadding
            background: null
            // Room for the eye button's height, so the row doesn't jump
            Layout.minimumHeight: root.password ? Theme.controlHeight : 0
            focus: true
            activeFocusOnTab: !root.listKeys
            verticalAlignment: TextInput.AlignVCenter
            hoverEnabled: false
            echoMode: root.password && !root.revealed ? TextInput.Password : TextInput.Normal
            color: Theme.ink
            selectionColor: Theme.selection
            selectedTextColor: Theme.ink
            font.family: Theme.font
            font.pixelSize: Theme.fontSize
            clip: true

            Keys.onPressed: event => root.press(event)

            Label {
                anchors.fill: parent
                visible: input.text === "" && root.placeholder !== ""
                verticalAlignment: Text.AlignVCenter
                text: root.placeholder
                color: Theme.inkMuted
            }
        }

        Label {
            visible: root.note !== ""
            text: root.note
            color: Theme.inkMuted
            font.pixelSize: Theme.smallFontSize
        }

        IconButton {
            visible: root.password
            icon.name: root.revealed ? "eye-off" : "eye"
            name: root.revealed ? "Hide password" : "Show password"
            onClicked: root.revealed = !root.revealed
        }

        RowLayout {
            id: trailingSlot

            // Only as wide as its items (a nested layout fills by default); gone while empty
            Layout.fillWidth: false
            visible: children.length > 0
            spacing: Theme.rowPadding
        }
    }

    Hairline {
        anchors.bottom: parent.bottom
        width: parent.width
        visible: root.underline
    }
}

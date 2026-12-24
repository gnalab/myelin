pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import qs.theme
import qs.ui.widgets

// Text in a module at the row inset: `text` (secondary, in `tone`), then `code` (a command that helps) under
// it; both wrap, an empty one takes no room
T.Control {
    id: root

    property string text: ""
    property string tone: ""
    property string code: ""

    Layout.fillWidth: true
    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: implicitContentHeight + topPadding + bottomPadding
    horizontalPadding: Theme.rowPadding

    contentItem: ColumnLayout {
        spacing: Theme.rowGap

        Label {
            Layout.fillWidth: true
            visible: root.text !== ""
            text: root.text
            textFormat: Text.PlainText
            role: "secondary"
            tone: root.tone
            wrapMode: Text.Wrap
        }

        Label {
            Layout.fillWidth: true
            visible: root.code !== ""
            text: root.code
            textFormat: Text.PlainText
            role: "code"
            wrapMode: Text.WrapAnywhere
        }
    }
}

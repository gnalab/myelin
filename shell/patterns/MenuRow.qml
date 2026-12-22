pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import qs.theme
import qs.widgets

// One Menu entry: a choice row, a separator (a Divider) or a title. Separators, titles and disabled
// entries are disabled items without tab focus, so T.Menu's keys and hover skip them. A row shows its
// icon (with `lead`), text, detail (a Theme.good dot before it with `dot`), a check and a › for a
// submenu. `entry` is duck-typed (see Menu).
T.MenuItem {
    id: root

    property var entry: (subMenu as Menu)?.parentEntry ?? null
    property bool lead: false
    property real radius: 0
    readonly property bool separator: entry?.isSeparator === true
    readonly property bool title: entry?.isTitle === true
    readonly property bool usable: !separator && !title && entry?.enabled !== false
    readonly property string glyph: entry?.icon ?? ""
    // An image source (a url, a path) rather than a Lucide name
    readonly property bool glyphIsImage: /^(\/|[a-z]+:)/.test(glyph)

    enabled: usable
    focusPolicy: usable ? Qt.StrongFocus : Qt.NoFocus
    hoverEnabled: true
    padding: 0
    text: entry?.text ?? ""
    implicitHeight: separator ? divider.implicitHeight : title ? titleLabel.implicitHeight + Theme.gapTight : Theme.menuRowHeight
    implicitWidth: separator ? 0 : (title ? titleLabel.implicitWidth : line.implicitWidth) + 2 * Theme.rowPadding

    background: Rectangle {
        visible: root.usable && root.highlighted
        radius: root.radius
        color: Theme.selection
    }

    contentItem: Item {
        Divider {
            id: divider

            width: parent.width
            visible: root.separator
        }

        Label {
            id: titleLabel

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.rowPadding
            anchors.rightMargin: Theme.rowPadding
            anchors.verticalCenter: parent.verticalCenter
            visible: root.title
            text: root.title ? root.entry?.text ?? "" : ""
            textFormat: Text.PlainText
            role: "secondary"
            color: Theme.inkMuted
        }

        RowLayout {
            id: line

            anchors.fill: parent
            anchors.leftMargin: Theme.rowPadding
            anchors.rightMargin: Theme.rowPadding
            visible: !root.separator && !root.title
            opacity: root.usable ? 1 : Theme.disabledOpacity
            spacing: Theme.rowPadding

            Item {
                Layout.preferredWidth: Theme.rowIconSize
                Layout.preferredHeight: Theme.rowIconSize
                visible: root.lead

                Icon {
                    anchors.centerIn: parent
                    width: Theme.iconMedium
                    height: Theme.iconMedium
                    visible: root.glyph !== "" && !root.glyphIsImage
                    name: root.glyphIsImage ? "" : root.glyph
                }

                Image {
                    anchors.fill: parent
                    visible: root.glyphIsImage
                    source: root.glyphIsImage ? root.glyph : ""
                    sourceSize.width: Theme.rowIconSize
                    sourceSize.height: Theme.rowIconSize
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }
            }

            Label {
                Layout.fillWidth: true
                text: root.entry?.text ?? ""
                textFormat: Text.PlainText
            }

            StatusDot {
                visible: root.entry?.dot === true
                implicitWidth: Theme.statusDotSmall
                implicitHeight: Theme.statusDotSmall
                color: Theme.good
            }

            Label {
                visible: text !== ""
                text: root.entry?.detail ?? ""
                textFormat: Text.PlainText
                role: "secondary"
            }

            Icon {
                Layout.preferredWidth: Theme.iconSmall
                Layout.preferredHeight: Theme.iconSmall
                visible: root.entry?.checkState === Qt.Checked
                name: "check"
                color: Theme.accentInk
            }

            Icon {
                Layout.preferredWidth: Theme.iconSmall
                Layout.preferredHeight: Theme.iconSmall
                visible: root.entry?.hasChildren === true
                name: "chevron-right"
            }
        }
    }
}

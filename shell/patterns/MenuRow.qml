pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.theme
import qs.widgets

// One entry of a Menu: a choice row of Theme.menuRowHeight, or a separator
// (a Divider). The row: its icon on the lead column (`lead`: every row of
// the menu keeps that column, as one of them has an icon), the text, then at
// the end the entry's detail, a check while it is checked and a › when it
// opens a submenu. `lit`: the menu's current row (the selection's fill,
// corners `radius`). A disabled entry is dimmed and takes no pointer.
// `entry` is duck-typed: text, icon (an Icons path, or an image source such
// as a tray's), enabled, isSeparator, checkState, hasChildren, detail.
// `hovered` (the pointer moved onto it) and `clicked` go to the Menu.
Item {
    id: root

    readonly property string piece: "MenuRow"

    required property var entry
    property bool lead: false
    property bool lit: false
    property real radius: 0
    readonly property bool separator: entry?.isSeparator === true
    readonly property bool usable: !separator && entry?.enabled !== false
    readonly property string icon: entry?.icon ?? ""
    // An image source (a url, a path) rather than an Icons path
    readonly property bool iconIsImage: /^(\/|[a-z]+:)/.test(icon)

    signal hovered
    signal clicked

    Layout.fillWidth: true
    implicitHeight: separator ? divider.implicitHeight : Theme.menuRowHeight
    implicitWidth: separator ? 0 : line.implicitWidth + 2 * Theme.rowPadding

    Divider {
        id: divider

        width: root.width
        visible: root.separator
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.separator && root.lit
        radius: root.radius
        color: Theme.selection
    }

    RowLayout {
        id: line

        anchors.fill: parent
        anchors.leftMargin: Theme.rowPadding
        anchors.rightMargin: Theme.rowPadding
        visible: !root.separator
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
                visible: root.icon !== "" && !root.iconIsImage
                path: root.iconIsImage ? "" : root.icon
            }

            Image {
                anchors.fill: parent
                visible: root.iconIsImage
                source: root.iconIsImage ? root.icon : ""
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
            path: Icons.check
            color: Theme.accentInk
        }

        Icon {
            Layout.preferredWidth: Theme.iconSmall
            Layout.preferredHeight: Theme.iconSmall
            visible: root.entry?.hasChildren === true
            path: Icons.chevronRight
        }
    }

    HoverHandler {
        enabled: root.usable
        onPointChanged: if (hovered)
            root.hovered()
    }

    TapHandler {
        enabled: root.usable
        gesturePolicy: TapHandler.WithinBounds
        onTapped: root.clicked()
    }
}

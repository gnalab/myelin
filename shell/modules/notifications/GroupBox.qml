pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.patterns
import qs.theme
import qs.widgets

import "History.js" as History

// One app's notifications in the NotificationsView: a Box whose header shows icon, name,
// " · n" and a chevron (more than one entry: a click opens or closes the group), and Mute and
// Clear under the pointer. Then its EntryRows: all while open, else the newest.
Box {
    id: box

    required property var group
    // The NotificationsView; null while it is destroyed (module turned off), hence `view?.`
    required property var view
    readonly property int count: group.entries.length
    readonly property bool open: view?.openGroups[group.key] === true
    readonly property var app: Notifications.appInfo(group.key)
    readonly property bool headerHovered: hover.hovered

    header: Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        // Hover fill over the whole header line, padding included
        Item {
            x: -Theme.rowPadding
            y: -Theme.groupPadding
            width: parent.width + Theme.rowPadding + Theme.groupPadding
            height: parent.height + 2 * Theme.groupPadding

            HoverFill {
                radius: Theme.groupInnerRadius
                color: Theme.hover
                shown: hover.hovered
            }
        }

        HoverHandler {
            id: hover
        }

        TapHandler {
            enabled: box.count > 1
            onTapped: box.view.toggleGroup(box.group.key)
        }

        RowLayout {
            anchors.fill: parent
            spacing: Theme.gap

            Item {
                Layout.rightMargin: Theme.rowPadding - Theme.gap
                implicitWidth: Theme.rowIconSize
                implicitHeight: Theme.rowIconSize

                NotificationIcon {
                    anchors.centerIn: parent
                    size: Theme.rowIconSize
                    radius: Theme.smallRadius
                    image: box.app.image
                    icon: box.app.icon
                    app: box.group.appName
                }
            }

            // The name is cut first when room is short; the count follows it
            Item {
                Layout.fillWidth: true
                implicitHeight: name.implicitHeight

                Label {
                    id: name

                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width - (count.visible ? count.implicitWidth : 0))
                    text: box.group.appName
                    textFormat: Text.PlainText
                    role: "secondary"
                }

                Label {
                    id: count

                    anchors.verticalCenter: parent.verticalCenter
                    x: name.width
                    visible: box.count > 1
                    text: " · " + box.count
                    textFormat: Text.PlainText
                    role: "secondary"
                    fit: "value"
                    tabular: true
                }
            }

            IconButton {
                visible: hover.hovered
                enabled: Notifications.muteBlocked === ""
                icon.name: "bell-off"
                name: "Mute " + box.group.appName + (enabled ? "" : " · " + Notifications.muteBlocked)
                onClicked: Notifications.muteApp(box.group.key)
            }

            IconButton {
                visible: hover.hovered
                icon.name: "x"
                name: "Clear " + box.group.appName
                onClicked: Notifications.dismissGroup(box.group.key)
            }

            // Button-sized so the chevrons line up from box to box
            Item {
                visible: box.count > 1
                implicitWidth: Theme.controlHeight
                implicitHeight: Theme.controlHeight

                Icon {
                    anchors.centerIn: parent
                    width: Theme.iconSmall
                    height: Theme.iconSmall
                    name: box.open ? "chevron-down" : "chevron-right"
                    color: Theme.inkDim
                }
            }
        }
    }

    Repeater {
        model: History.shown(box.group, box.view?.openGroups ?? {})

        EntryRow {
            required property NotificationEntry modelData

            entry: modelData
            view: box.view
        }
    }
}

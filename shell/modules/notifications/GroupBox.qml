pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.patterns
import qs.theme
import qs.widgets

import "History.js" as History

// An app's notifications in the notifications view (`view`), grouped: a Box
// (design "System" B) whose header is the app's icon on the lead column,
// its name and, with more than one entry, " · n" and a chevron (right
// closed, down open; the header is then a click that opens or closes the
// group). Under the pointer the header lights and Mute and Clear (quiet
// icon buttons) show before the chevron; the name gives way only to them.
// While Mute can't write notifications.muted (Notifications.muteBlocked) it
// is greyed out, its name saying why. Under the header the app's entries
// (EntryRow): all of them while open, else the newest.
Box {
    id: box

    required property var group
    // The NotificationsView; null while it goes away (the module turned
    // off), hence `view?.` in the bindings
    required property var view
    readonly property int count: group.entries.length
    readonly property bool open: view?.openGroups[group.key] === true
    // Its icon: the notifications' own, else the desktop entry's
    readonly property var app: Notifications.appInfo(group.key)
    readonly property bool headerHovered: hover.hovered

    header: Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        // The hover fill across the box's whole header line, its padding
        // included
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

            // On the lead column, the name on the text column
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

            // The name (cut first when the room is short), the count right
            // after it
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
                icon: Icons.bellOff
                name: "Mute " + box.group.appName + (enabled ? "" : " · " + Notifications.muteBlocked)
                onClicked: Notifications.muteApp(box.group.key)
            }

            IconButton {
                visible: hover.hovered
                icon: Icons.x
                name: "Clear " + box.group.appName
                onClicked: Notifications.dismissGroup(box.group.key)
            }

            // In a box as big as the buttons, so they and the chevron line
            // up from box to box
            Item {
                visible: box.count > 1
                implicitWidth: Theme.controlHeight
                implicitHeight: Theme.controlHeight

                Icon {
                    anchors.centerIn: parent
                    width: Theme.iconSmall
                    height: Theme.iconSmall
                    path: box.open ? Icons.chevronDown : Icons.chevronRight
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

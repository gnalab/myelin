pragma ComponentBehavior: Bound

import QtQuick

import qs.ui.controls
import qs.ui.patterns
import qs.ui.widgets

import "History.js" as History

// One app's notifications: a Box whose head row shows icon, name and " · n" with the fold chevron at its
// end (more than one entry: a click opens or closes the group), Mute and Clear under the pointer; then its
// EntryRows (all while open, else the newest).
Box {
    id: box

    required property var group
    // The NotificationsView; null while it is destroyed (module turned off), hence `view?.`
    required property var view
    readonly property int count: group.entries.length
    readonly property bool open: view?.openGroups[group.key] === true
    readonly property var app: Notifications.appInfo(group.key)

    // A one-line head in a list of two-line entries
    head: ItemRow {
        lines: 1
        clickable: box.count > 1
        chevron: box.count < 2 ? "" : box.open ? "down" : "right"
        title: box.group.appName
        onClicked: box.view.toggleGroup(box.group.key)

        lead: NotificationIcon {
            image: box.app.image
            icon: box.app.icon
            app: box.group.appName
        }

        tag: Label {
            visible: box.count > 1
            text: "· " + box.count
            textFormat: Text.PlainText
            role: "secondary"
            fit: "value"
            tabular: true
        }

        actions: [
            IconButton {
                enabled: Notifications.muteBlocked === ""
                icon.name: "bell-off"
                name: "Mute " + box.group.appName + (Notifications.muteBlocked === "" ? "" : " · " + Notifications.muteBlocked)
                onClicked: Notifications.muteApp(box.group.key)
            },
            IconButton {
                icon.name: "x"
                name: "Clear " + box.group.appName
                onClicked: Notifications.dismissGroup(box.group.key)
            }
        ]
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

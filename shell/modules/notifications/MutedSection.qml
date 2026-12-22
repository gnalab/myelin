pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.patterns
import qs.theme
import qs.widgets

// Muted apps (notifications.muted) at the end of the NotificationsView: a Divider and a folding
// Section (`view.mutedOpen`) with a row per app and Unmute. An app without a known name shows its
// key in mono. The status line shows Notifications.muteBlocked. Hidden when none is muted.
ColumnLayout {
    id: root

    // The NotificationsView; null while it is destroyed (module turned off), hence `view?.`
    required property var view
    readonly property int count: Notifications.mutedApps.length

    Layout.fillWidth: true
    visible: count > 0
    spacing: 0

    Divider {}

    Section {
        id: section

        title: "Muted · " + root.count + (root.count === 1 ? " app" : " apps")
        status: Notifications.muteBlocked
        folds: true
        onToggled: root.view.mutedOpen = !folded

        Binding {
            target: section
            property: "folded"
            value: root.view?.mutedOpen !== true
        }

        Repeater {
            model: root.view?.mutedOpen === true ? Notifications.mutedApps : []

            ItemRow {
                id: muted

                required property string modelData
                readonly property var app: Notifications.appInfo(modelData)

                title: app.name
                mono: !app.named
                clickable: false
                lead: NotificationIcon {
                    size: Theme.rowIconSize
                    radius: Theme.smallRadius
                    image: muted.app.image
                    icon: muted.app.icon
                    app: muted.app.name
                }
                trailing: Button {
                    enabled: Notifications.muteBlocked === ""
                    text: "Unmute"
                    onClicked: Notifications.unmuteApp(muted.modelData)
                }
            }
        }
    }
}

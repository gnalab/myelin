pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.patterns
import qs.theme
import qs.widgets

// The muted apps (notifications.muted) at the end of the notifications view
// (`view`; design "System" D), a group like any other: a Divider, then a
// Section "Muted · n apps" that folds (`view.mutedOpen`, closed each time
// the view opens), a row per app with Unmute. An app's name and icon come
// from its newest entry, else its desktop entry; with neither its key shows
// as what it is, in the code role, and the bell. While Unmute can't write
// notifications.muted (Notifications.muteBlocked, e.g. "Declared in
// settings.json") the Section's status line says why and Unmute is greyed
// out. None muted: nothing.
ColumnLayout {
    id: root

    // The NotificationsView; null while it goes away (the module turned
    // off), hence `view?.` in the bindings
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

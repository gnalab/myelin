pragma ComponentBehavior: Bound

import QtQuick

import qs.ui.controls
import qs.island
import qs.ui.patterns
import qs.services
import qs.theme
import qs.ui.widgets

import "History.js" as History

// One notification in NotificationsView, a two-line ItemRow: picture or app icon, summary (`showApp`: app
// name first), body (links via Notifications.openLink), progress, age (× under the pointer). Open while
// selected with the selection shown (view.fillShown, after a key or a click): the body on up to four lines,
// its actions on the row's actions line (a FoldRow), default first. A click (not on a link or button) goes to
// view.clicked(); the selected row reports itself through view.rowSelected as it moves or grows.
ItemRow {
    id: row

    required property NotificationEntry entry
    // The NotificationsView; null while it is destroyed (module turned off), hence `view?.`
    required property var view
    property bool showApp: false
    // The view's selection, shown or not
    readonly property bool current: entry.entryId === view?.selectedId
    readonly property bool open: current && view?.fillShown === true
    readonly property var app: Notifications.appInfo(entry.appKey)
    readonly property var entryActions: History.actionOrder(entry.actions)

    selected: open
    actionsOnSelect: false
    title: showApp ? entry.appName + " · " + entry.summary : entry.summary
    titleTone: entry.critical ? "bad" : ""
    subtitle: Notifications.styledText(History.bodyLine(entry))
    subtitleStyled: true
    subtitleColor: Theme.inkDim
    subtitleLines: open ? 4 : 1
    progress: entry.progress >= 0 ? entry.progress / 100 : -1
    // Restored entries have no actions
    actionLine: open && entryActions.length > 0 ? actionsLine : null

    onClicked: view.clicked(entry)
    onLinkActivated: link => Notifications.openLink(link)
    onCurrentChanged: {
        if (current)
            view.rowSelected(row);
    }
    onYChanged: {
        if (current)
            view.rowSelected(row);
    }
    onHeightChanged: {
        if (current)
            view.rowSelected(row);
    }
    Component.onCompleted: {
        if (current)
            view.rowSelected(row);
    }

    lead: NotificationIcon {
        image: row.entry.image !== "" ? row.entry.image : row.app.image
        icon: row.app.icon
        app: row.entry.appName
    }

    trailing: Label {
        text: History.age(Clock.now.getTime(), row.entry.time)
        role: "secondary"
        fit: "value"
        tabular: true
    }

    actions: IconButton {
        icon.name: "x"
        name: "Dismiss"
        onClicked: Notifications.dismiss(row.entry)
    }

    Component {
        id: actionsLine

        FoldRow {
            id: actionFold

            objectName: "actions"
            menuHost: IslandState
            items: row.entryActions.map((a, i) => ({
                        text: History.actionLabel(a),
                        kind: History.actionKind(i),
                        action: a
                    }))
            delegate: Button {
                property var modelData

                kind: modelData?.kind ?? "secondary"
                text: modelData?.text ?? ""
                onClicked: actionFold.picked(modelData)
            }
            onPicked: e => Notifications.invoke(row.entry, e.action.identifier)
        }
    }
}

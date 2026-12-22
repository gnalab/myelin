pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

import "History.js" as History

// One notification in the NotificationsView: picture or app icon, summary (`showApp`: app name
// first), body (one line, four while selected; links open via Notifications.openLink), progress
// bar, age (× under the pointer). While selected, its actions on a FoldRow, default first. Lead and
// age stay centred on the first two lines. A click (not on a link or button) goes to view.clicked();
// the selected row reports itself through view.rowSelected whenever it moves or grows.
Item {
    id: row

    required property NotificationEntry entry
    // The NotificationsView; null while it is destroyed (module turned off), hence `view?.`
    required property var view
    property bool showApp: false
    readonly property bool selected: entry.entryId === view?.selectedId
    readonly property bool hovered: hover.hovered
    readonly property var app: Notifications.appInfo(entry.appKey)
    readonly property var actions: History.actionOrder(entry.actions)
    // Height of the summary and the first body line: lead and age centre on it
    readonly property real firstLines: summary.implicitHeight + (body.visible ? Theme.bodyLineHeight : 0)
    // Puts those two lines in the middle of a tall row
    readonly property real textTop: Math.max(Theme.rowInset, Math.round((Theme.rowHeightTall - firstLines) / 2))

    Layout.fillWidth: true
    implicitHeight: Math.max(Theme.rowHeightTall, textTop + texts.implicitHeight + textTop)

    onSelectedChanged: {
        if (selected)
            view.rowSelected(row);
    }
    onYChanged: {
        if (selected)
            view.rowSelected(row);
    }
    onHeightChanged: {
        if (selected)
            view.rowSelected(row);
    }
    Component.onCompleted: {
        if (selected)
            view.rowSelected(row);
    }

    SelectionFill {
        radius: Theme.rowRadius
        selected: row.selected && row.view?.fillShown === true
        hovered: hover.hovered
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        onTapped: if (body.hoveredLink === "")
            row.view.clicked(row.entry)
    }

    RowLayout {
        x: Theme.rowPadding
        y: row.textTop
        width: row.width - 2 * Theme.rowPadding
        spacing: Theme.rowPadding

        Item {
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: Math.round((row.firstLines - height) / 2)
            implicitWidth: Theme.rowIconSize
            implicitHeight: Theme.rowIconSize

            NotificationIcon {
                anchors.centerIn: parent
                size: Theme.rowIconSize
                radius: Theme.smallRadius
                image: row.entry.image !== "" ? row.entry.image : row.app.image
                icon: row.app.icon
                app: row.entry.appName
            }
        }

        ColumnLayout {
            id: texts

            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            spacing: 0

            Label {
                id: summary

                Layout.fillWidth: true
                text: row.showApp ? row.entry.appName + " · " + row.entry.summary : row.entry.summary
                textFormat: Text.PlainText
                tone: row.entry.critical ? "bad" : ""
            }

            Label {
                id: body

                Layout.fillWidth: true
                visible: text !== ""
                text: Notifications.styledText(History.bodyLine(row.entry))
                textFormat: Text.StyledText
                linkColor: Theme.accentInk
                role: "secondary"
                wrapMode: Text.Wrap
                maximumLineCount: row.selected ? 4 : 1
                lineHeightMode: Text.FixedHeight
                lineHeight: Theme.bodyLineHeight
                onLinkActivated: link => Notifications.openLink(link)
            }

            Track {
                Layout.fillWidth: true
                Layout.topMargin: Theme.gap
                visible: row.entry.progress >= 0
                color: Theme.track
                value: row.entry.progress / 100
            }

            // Restored entries have no actions
            FoldRow {
                id: actionLine

                objectName: "actions"
                Layout.fillWidth: true
                Layout.topMargin: Theme.gapMedium
                Layout.bottomMargin: Theme.gapSmall
                menuHost: IslandState
                visible: row.selected && row.actions.length > 0
                items: row.selected ? row.actions.map((a, i) => ({
                            text: History.actionLabel(a),
                            kind: History.actionKind(i),
                            action: a
                        })) : []
                delegate: Button {
                    property var modelData

                    kind: modelData?.kind ?? "secondary"
                    text: modelData?.text ?? ""
                    onClicked: actionLine.picked(modelData)
                }
                onPicked: e => Notifications.invoke(row.entry, e.action.identifier)
            }
        }

        // Age, or × under the pointer; as wide as the wider so the swap moves nothing
        Item {
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: Math.round((row.firstLines - height) / 2)
            implicitWidth: Math.max(age.implicitWidth, dismiss.implicitWidth)
            implicitHeight: dismiss.implicitHeight

            Label {
                id: age

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: !hover.hovered
                text: History.age(Clock.now.getTime(), row.entry.time)
                role: "secondary"
                fit: "value"
                tabular: true
            }

            IconButton {
                id: dismiss

                anchors.right: parent.right
                visible: hover.hovered
                icon.name: "x"
                name: "Dismiss"
                onClicked: Notifications.dismiss(row.entry)
            }
        }
    }
}

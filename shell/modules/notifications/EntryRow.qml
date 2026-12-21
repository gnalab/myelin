pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.patterns
import qs.services
import qs.theme
import qs.widgets

import "History.js" as History

// One notification as a row of the notifications view (`view`; design
// "System" C), on the rows' grid: its picture, else its app's icon, as the
// lead; the summary (in bad for a critical one; `showApp`: the app's name
// before it), the body under it (one line, four while selected; a link in
// it in the accent opens, Notifications.openLink), a progress value as a bar
// at the text's width under the body (its percent after the body); its age
// as the detail, and under the pointer × (dismiss) in the age's place. While
// selected its actions follow on a line of their own (the default one
// primary and first; what doesn't fit folds into "+n"). The lead and the age
// stay centred on the first two lines whatever opens under them.
//
// The selection fill while selected once the view shows it
// (`view.fillShown`), the hover fill under the pointer. A click (not on a
// link or a button) goes to view.clicked(); the selected row tells the view
// where it is (view.rowSelected) whenever it moves or grows.
Item {
    id: row

    required property NotificationEntry entry
    // The NotificationsView; null while it goes away (the module turned
    // off), hence `view?.` in the bindings
    required property var view
    property bool showApp: false
    readonly property bool selected: entry.entryId === view?.selectedId
    readonly property bool hovered: hover.hovered
    // The app's icon for an entry without a picture
    readonly property var app: Notifications.appInfo(entry.appKey)
    // The default action first (History.actionKind makes it primary)
    readonly property var actions: Array.from(entry.actions).sort((a, b) => (b.identifier === "default") - (a.identifier === "default"))
    // The summary's line and the body's first: where the lead and the age
    // are centred
    readonly property real firstLines: summary.implicitHeight + (body.visible ? Theme.bodyLineHeight : 0)
    // Above the text: a row's height with those two lines in its middle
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
    // The actions' FoldRow empties first: torn down with it its buttons
    // read their gone parent and warn (patterns/FoldRow.qml, its slot's
    // anchors)
    Component.onDestruction: actionLine.items = []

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

        // The lead column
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

            // On the selected entry, while the app's notification lives
            // (restored entries have none)
            FoldRow {
                id: actionLine

                objectName: "actions"
                Layout.fillWidth: true
                Layout.topMargin: Theme.gapMedium
                Layout.bottomMargin: Theme.gapSmall
                visible: row.selected && row.actions.length > 0
                items: row.selected ? row.actions.map(a => ({
                            text: History.actionLabel(a),
                            action: a
                        })) : []
                delegate: Button {
                    property var modelData

                    kind: modelData ? History.actionKind(modelData.action) : "secondary"
                    text: modelData?.text ?? ""
                    onClicked: actionLine.picked(modelData)
                }
                onPicked: e => Notifications.invoke(row.entry, e.action.identifier)
            }
        }

        // Its age, or under the pointer × in its place; as wide as the wider
        // of the two, so the swap moves nothing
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
                icon: Icons.x
                name: "Dismiss"
                onClicked: Notifications.dismiss(row.entry)
            }
        }
    }
}

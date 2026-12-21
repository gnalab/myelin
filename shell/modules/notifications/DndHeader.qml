pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.patterns
import qs.services
import qs.theme

import "History.js" as History

// Do not disturb as the notifications view's header (design "System" A): a
// PanelHeader, its state as the status line ("Off", "On", "On until 10:41")
// and its switch at the end (Notifications.toggleDnd: on for
// notifications.dnd.duration, 0 until turned off). Under it the buttons that
// set its time, a FoldRow (`steps`): "−1h" (the first notifications.dnd.steps
// entry off the end, Notifications.subtractDnd; dimmed unless it is on with
// an end; it never folds), a button per step ("+1h": that much more,
// Notifications.addDnd) and with notifications.dnd.morning "Until HH:MM";
// those that don't fit fold into "+n", a Menu with the rest. ∞ (on until
// turned off; primary while it is) stands at the line's end and never folds.
ColumnLayout {
    id: root

    readonly property var stepMinutes: Settings.values.notifications.dnd.steps
    readonly property string morning: Settings.values.notifications.dnd.morning
    // The FoldRow's entries: { text, kind ("less", "step", "morning"),
    // minutes, enabled }
    readonly property var entries: {
        const first = stepMinutes[0] ?? 0;
        const out = [];
        if (first > 0)
            out.push({
                text: "−" + History.stepLabel(first).slice(1),
                kind: "less",
                minutes: first,
                enabled: Notifications.dnd && Notifications.dndUntil > 0
            });
        for (const m of stepMinutes)
            out.push({
                text: History.stepLabel(m),
                kind: "step",
                minutes: m
            });
        if (morning !== "")
            out.push({
                text: "Until " + morning,
                kind: "morning"
            });
        return out;
    }
    readonly property alias steps: stepRow
    readonly property alias forever: foreverButton

    // FoldRow's buttons go first: torn down with it they read their gone
    // parent and warn (patterns/FoldRow.qml, its slot's anchors)
    Component.onDestruction: stepRow.items = []

    // A time button, from the line or the "+n" Menu
    function use(e: var): void {
        if (e.kind === "less")
            Notifications.subtractDnd(e.minutes);
        else if (e.kind === "step")
            Notifications.addDnd(e.minutes);
        else
            Notifications.setDndUntilMorning();
    }

    objectName: "dnd"
    Layout.fillWidth: true
    spacing: Theme.bodyGap

    PanelHeader {
        title: "Do not disturb"
        status: History.dndText(Notifications.dnd, Notifications.dndUntil, Clock.now)

        trailing: Switch {
            name: "Do not disturb"
            checked: Notifications.dnd
            onToggled: Notifications.toggleDnd()
        }
    }

    // A button's label on the text inset, ∞ ending where the switch ends
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Theme.rowPadding - Theme.buttonPadding
        Layout.rightMargin: Theme.rowPadding
        spacing: Theme.gap

        FoldRow {
            id: stepRow

            Layout.fillWidth: true
            items: root.entries
            keep: root.entries.filter(e => e.kind === "less")
            delegate: Button {
                property var modelData

                enabled: modelData?.enabled !== false
                text: modelData?.text ?? ""
                onClicked: stepRow.picked(modelData)
            }
            onPicked: e => root.use(e)
        }

        Button {
            id: foreverButton

            kind: Notifications.dnd && Notifications.dndUntil <= 0 ? "primary" : "secondary"
            text: "∞"
            onClicked: Notifications.setDnd(true, 0)
        }
    }
}

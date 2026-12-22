pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.island
import qs.patterns
import qs.services
import qs.theme

import "History.js" as History

// Do not disturb header of the notifications view: a PanelHeader with the state ("On until
// 10:41") and a switch, then a FoldRow of time buttons (`steps`): "−1h" (first
// notifications.dnd.steps entry subtracted, enabled only with an end, never folds), one "+" button
// per step, "Until HH:MM" with notifications.dnd.morning; then ∞ (until turned off), never folded.
ColumnLayout {
    id: root

    readonly property var stepMinutes: Settings.values.notifications.dnd.steps
    readonly property string morning: Settings.values.notifications.dnd.morning
    // FoldRow items: { text, kind ("less", "step", "morning"), minutes, enabled }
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
            onClicked: Notifications.toggleDnd()
        }
    }

    // Button labels on the text inset; ∞ ends where the switch ends
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Theme.rowPadding - Theme.buttonPadding
        Layout.rightMargin: Theme.rowPadding
        spacing: Theme.gap

        FoldRow {
            id: stepRow

            Layout.fillWidth: true
            menuHost: IslandState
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

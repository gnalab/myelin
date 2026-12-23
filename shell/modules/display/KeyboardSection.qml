pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.lib
import qs.patterns

// Keyboard light in the Look panel, the only level of its kind: the main form. With at most 4 levels
// above off it is a level of steps (ticks on the bar, snapping, the value naming the step; keys and
// the wheel move a step). More levels: the plain bar with a percent, which takes typing. Absent without
// a keyboard light.
PanelSection {
    id: root

    readonly property var light: Brightness.keyboard
    // One name per raw level from Off up, while its max is at most 4; else none (the plain bar)
    readonly property var stepNames: {
        const max = light?.max ?? 0;
        if (max < 1 || max > 4)
            return [];
        const named = [["On"], ["Low", "High"], ["Low", "Medium", "High"]];
        return ["Off"].concat(named[max - 1] ?? Array.from({
            length: max
        }, (_, i) => String(i + 1)));
    }
    readonly property bool stepped: stepNames.length > 1

    objectName: "look.keyboard"
    present: light !== null
    title: "Keyboard"
    focusTarget: levelKeys
    // The Display section lists the levels' keys when it shows
    keys: Brightness.displays.length > 0 ? [] : [
        {
            keys: "← → · wheel",
            text: "Step the level"
        }
    ].concat(stepped ? [] : [
        {
            keys: "Enter",
            text: "Type its value"
        }
    ])

    // Opened on this section: the keys, the level not focused
    function takeKeys(from: var): void {
        levelKeys.take(null);
    }

    LevelKeys {
        id: levelKeys

        implicitHeight: column.implicitHeight
        rows: () => [row]

        ColumnLayout {
            id: column

            width: parent.width
            spacing: 0

            LevelRow {
                id: row

                icon: "keyboard"
                step: levelKeys.step
                value: root.light?.level ?? 0
                valueText: root.stepped ? root.stepNames[Math.round(Math.max(0, Math.min(1, value)) * (root.stepNames.length - 1))] : Format.percent(value)
                // A value naming a step has no field (LevelRow types percents)
                typing: true
                onMoved: value => Brightness.setLevel(root.light, value)
                onTyped: value => Brightness.setLevel(root.light, value)
            }
        }

        // Steps as ticks on the bar (LevelRow's own steps are a Segmented)
        Binding {
            target: row.control
            property: "steps"
            value: root.stepNames.length
        }
    }
}

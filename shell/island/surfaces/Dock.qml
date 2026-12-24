pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.lib
import qs.registry
import qs.theme
import qs.ui.widgets

// Icons in the lip under the bar, one per state, in the sections of dock.sections with a VRule between two,
// Theme.dockGroupGap on either side. An off state has no icon, nor one whose view isn't docked (PanelView.docked); an empty section drops
// with its divider. An icon is its registry icon unless the view's dockLive says otherwise. With a panel
// open, the wheel over the dock steps to the previous or next panel.
Item {
    id: root

    // By registry id (IslandBody.panels): their dockLive
    required property var panels

    // Up: previous, down: next. After a step the deltas of dockScrollGap are dropped.
    function scrolled(event: WheelEvent): void {
        const step = wheelSteps.step(event);
        if (step !== 0)
            IslandState.stepPanel(step, false);
    }

    // For the frame's tab; kept while no icon is open, so a sinking tab stays in place
    property real openCentre: 0

    readonly property var sections: IslandState.dockSections

    // A panel opened by keybind or IPC whose view isn't in dock.sections gets no tab (openCentre would be stale)
    readonly property bool openShown: sections.some(items => items.includes(IslandState.mode))
    // Its VRules stand in the dock (Place.js)
    readonly property string place: "dock"

    implicitWidth: row.implicitWidth + 2 * Theme.dockPadding
    implicitHeight: Theme.dockHeight

    // Only with a panel open; the vertical wheel only
    WheelHandler {
        target: null
        enabled: IslandState.rank(IslandState.mode) === 3
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onEnabledChanged: wheelSteps.sum = 0
        onWheel: event => root.scrolled(event)
    }

    WheelSteps {
        id: wheelSteps

        interval: Theme.dockScrollGap
    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: Theme.dockGroupGap

        Repeater {
            model: root.sections

            Row {
                id: section

                required property var modelData
                required property int index

                spacing: Theme.dockGroupGap

                VRule {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: section.index > 0
                }

                Row {
                    id: icons

                    spacing: Theme.dockIconSpacing

                    Repeater {
                        model: section.modelData

                        DockItem {
                            id: item

                            required property string modelData
                            readonly property var shows: root.panels[modelData]?.dockLive ?? {}

                            mode: modelData
                            title: Views.byId(modelData)?.title ?? modelData
                            icon: shows.icon ?? Views.byId(modelData)?.icon ?? ""
                            color: shows.color ?? Theme.inkDim
                            count: shows.count ?? 0
                            pulses: shows.pulses ?? 0
                            // A sections change tears the delegates down, and this binding runs once more
                            // with its section already gone
                            centreInDock: section && icons ? row.x + section.x + icons.x + x + glyphCentre : 0

                            Binding {
                                target: root
                                property: "openCentre"
                                value: item.centreInDock
                                when: item.open
                                restoreMode: Binding.RestoreNone
                            }
                        }
                    }
                }
            }
        }
    }
}

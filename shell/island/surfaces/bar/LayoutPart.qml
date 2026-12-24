pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.lib
import qs.services
import qs.settings
import qs.theme
import qs.ui.widgets

// The layout's short name ("EN"), with more than one layout under bar.layout "auto". A click: the next
// layout; the wheel: next or previous.
BarPart {
    id: root

    function scrolled(event: WheelEvent): void {
        const step = notches.step(event);
        if (step !== 0)
            Compositor.switchLayout(step);
    }

    shown: Settings.values.bar.layout === "auto" && Compositor.layoutCount > 1
    clickable: true
    wheels: true
    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    onClicked: Compositor.switchLayout(1)
    onWheeled: (event, horizontal) => {
        if (!horizontal)
            root.scrolled(event);
    }

    WheelSteps {
        id: notches

        interval: Theme.layoutScrollGap
    }

    Label {
        id: layout

        text: Compositor.layoutShort
        role: "strong"
        color: root.hovered ? Theme.ink : Theme.inkDim

        CaptionSource {
            hovered: root.hovered
            icon: "keyboard"
            name: "Keyboard layout"
            detail: Compositor.layoutName
        }
    }
}

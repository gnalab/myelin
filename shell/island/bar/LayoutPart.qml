pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.lib
import qs.services
import qs.theme
import qs.widgets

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
    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    WheelSteps {
        id: notches

        interval: Theme.layoutScrollGap
    }

    Label {
        id: layout

        text: Compositor.layoutShort
        color: layoutHover.hovered ? Theme.ink : Theme.inkDim
        font.pixelSize: Theme.smallFontSize
        font.weight: Font.DemiBold

        HoverHandler {
            id: layoutHover

            margin: Theme.hitMargin
        }

        TapHandler {
            margin: Theme.hitMargin
            onTapped: Compositor.switchLayout(1)
        }

        WheelHandler {
            target: null
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => root.scrolled(event)
        }

        CaptionSource {
            hovered: layoutHover.hovered
            icon: "keyboard"
            name: "Keyboard layout"
            detail: Compositor.layoutName
        }
    }
}

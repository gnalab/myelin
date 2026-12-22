pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.island.bar
import qs.lib
import qs.services
import qs.theme
import qs.widgets

// Tray bar part. Where it folds (`room` >= 0, BarView.foldZone) it draws the mic glyph, as many
// icons as fit (at most tray.max) and a +n chip opening TrayView; elsewhere all icons. One Repeater
// over Tray.shown, hiding past `count`: a new model would rebuild the icons and close an open menu.
BarPart {
    id: root

    // Widest +n chip: tabular digits, as many as the tray has items
    readonly property real chipReserve: Math.ceil(chipMetrics.advanceWidth) + 2 * Theme.pillPadding
    readonly property real step: Theme.trayIconSize + Theme.traySpacing
    readonly property real micStep: Bus.micShown ? step : 0
    // tray.tint colour; under "color" only the mic glyph uses it
    readonly property color tint: Settings.values.tray.tint === "accent" ? Theme.accentInk : Settings.values.tray.tint === "mono" ? Theme.inkDim : Theme.ink

    // Icons of `total` that fit in `room` px, at most `max` (0: no limit), keeping room for the
    // chip when not all fit
    function fitCount(total: int, room: real, max: int): int {
        if (total * step - Theme.traySpacing <= room && (max === 0 || total <= max))
            return total;
        const fit = Math.max(0, Math.floor((room - chipReserve) / step));
        return Math.min(total, fit, max > 0 ? max : total);
    }

    count: room < 0 ? icons.count : Math.min(fitCount(Tray.shown.length, room - micStep, Settings.values.tray.max), icons.count)
    shown: icons.count > 0 || tray.mic
    implicitWidth: tray.implicitWidth
    implicitHeight: tray.implicitHeight

    TextMetrics {
        id: chipMetrics

        font.family: Theme.font
        font.pixelSize: Theme.tinyFontSize
        font.features: Theme.tabularDigits
        text: "+" + Tray.shown.length
    }

    Row {
        id: tray

        // Only where the part folds
        readonly property bool mic: root.room >= 0 && Bus.micShown

        spacing: Theme.traySpacing

        // Microphone in use; a click opens Sound
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: tray.mic
            implicitWidth: Theme.trayIconSize
            implicitHeight: Theme.trayIconSize
            name: "mic"
            color: root.tint

            HoverHandler {
                id: micHover

                margin: Theme.hitMargin
            }

            TapHandler {
                margin: Theme.hitMargin
                enabled: IslandState.enabled("sound")
                onTapped: IslandState.togglePanel("sound")
            }

            CaptionSource {
                hovered: micHover.hovered
                icon: "mic"
                name: "Microphone"
                detail: Format.inUseBy(Bus.micApps)
            }
        }

        Repeater {
            id: icons

            model: Tray.shown

            TrayItem {
                required property var modelData
                required property int index

                item: modelData
                tint: root.tint
                visible: index < root.count
            }
        }

        // Accent dot while a folded item needs attention
        Pill {
            id: chip

            readonly property int more: icons.count - root.count

            anchors.verticalCenter: parent.verticalCenter
            visible: more > 0
            text: "+" + chip.more
            lit: chipHover.hovered

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.bottom
                anchors.topMargin: 1
                visible: Tray.shown.slice(root.count).some(i => Tray.needsAttention(i))
                width: Theme.attentionDot
                height: width
                radius: width / 2
                color: Theme.accentInk
            }

            HoverHandler {
                id: chipHover
            }

            TapHandler {
                onTapped: IslandState.togglePanel("tray")
            }

            CaptionSource {
                hovered: chipHover.hovered
                name: chip.more + " more"
            }
        }
    }
}

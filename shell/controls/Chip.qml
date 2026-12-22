pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.theme
import qs.widgets

// A value that opens a choice or names a mode (an output device, a screen):
// Qt's button as a pill at the control height (Theme.controlHeight) with an
// optional icon (`icon.name`, a Lucide name), the value as `text`, an
// optional dimmer `detail` after it (a Bluetooth output's battery) and, with
// `chevron`, a chevron: it opens a Menu. `dot`: a small dot before it in
// Theme.good (what it names is busy in the background: a media player
// playing that isn't the current one). `active`: lit in the accent while the
// thing it names is on; `menuOpen`: lit while its Menu is open (the view sets
// both). A click, Space (Qt's) or Enter (a held one once) emits `clicked`,
// and with `chevron` `opened` too (the view opens the Menu on it). A
// press takes no keyboard focus; keyboard focus from the view's keys shows
// the focus ring until the pointer clicks it. Disabled: dimmed, no hover.
// The chip takes the press, so a row under it doesn't see the click as its
// own. Narrower than its text (a layout's maximum width): the text elides at
// its end and scrolls while the pointer is on it (a ScrollingLabel, fit
// "name"); the rest keeps its size.
T.Button {
    id: root

    property string detail: ""
    property bool chevron: opens
    // The name before `chevron`, kept for the views that still set it
    property bool opens: false
    property bool dot: false
    property bool active: false
    property bool menuOpen: false
    readonly property bool lit: active || menuOpen
    // Everything but the text, with the gaps around it
    readonly property real restWidth: (dot ? Theme.statusDotSmall + Theme.chipGap : 0) + (icon.name !== "" ? Theme.iconSmall + Theme.chipGap : 0) + (detail !== "" ? detailLabel.implicitWidth + Theme.chipGap : 0) + (chevron ? Theme.iconSmall + Theme.chipGap : 0)

    signal opened

    // A click, from the pointer or a key
    function click(): void {
        clicked();
    }

    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    padding: 0
    implicitHeight: Theme.controlHeight
    implicitWidth: Math.ceil(label.implicitWidth) + restWidth + 2 * Theme.chipPadding
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.name: text
    Accessible.checked: lit

    onClicked: if (chevron)
        opened()

    // Enter clicks it (Space is Qt's); a held key clicks once, not at the
    // repeat rate (Space's repeats never reach the button)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            event.accepted = true;
            if (!event.isAutoRepeat)
                click();
        } else {
            event.accepted = event.isAutoRepeat && (event.key === Qt.Key_Space || event.key === Qt.Key_Select);
        }
    }
    Keys.onReleased: event => event.accepted = event.isAutoRepeat && (event.key === Qt.Key_Space || event.key === Qt.Key_Select)

    // A pointer press hides the focus ring (a passive handler: the press
    // stays the chip's)
    PointHandler {
        onActiveChanged: if (active)
            ring.pointerUsed()
    }

    background: Rectangle {
        radius: height / 2
        color: root.lit ? Theme.accentSoft : Theme.fill

        HoverFill {
            radius: parent.radius
            pressed: root.pressed
            shown: root.hovered || root.pressed
        }

        FocusRing {
            id: ring

            control: root
            cornerRadius: parent.radius
        }
    }

    contentItem: Item {
        Row {
            id: content

            anchors.centerIn: parent
            spacing: Theme.chipGap

            StatusDot {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.dot
                implicitWidth: Theme.statusDotSmall
                implicitHeight: Theme.statusDotSmall
                color: Theme.good
            }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.icon.name !== ""
                width: Theme.iconSmall
                height: Theme.iconSmall
                name: root.icon.name !== "" ? root.icon.name : "x"
                color: label.color
            }

            ScrollingLabel {
                id: label

                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, Math.min(Math.ceil(implicitWidth), root.width - 2 * Theme.chipPadding - root.restWidth))
                fit: "name"
                // The pointer anywhere on the chip
                hot: root.hovered
                text: root.text
                color: root.lit ? Theme.accentInk : Theme.inkDim
                font.pixelSize: Theme.smallFontSize
            }

            Label {
                id: detailLabel

                anchors.verticalCenter: parent.verticalCenter
                visible: root.detail !== ""
                text: root.detail
                elide: Text.ElideNone
                color: root.lit ? Theme.accentInk : Theme.inkMuted
                tabular: true
                font.pixelSize: Theme.smallFontSize
            }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.chevron
                width: Theme.iconSmall
                height: Theme.iconSmall
                name: "chevron-down"
                color: label.color
            }
        }
    }
}

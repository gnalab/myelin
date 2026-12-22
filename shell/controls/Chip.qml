pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.theme
import qs.widgets

// A value that opens a choice or names a mode (an output device, a screen): Qt's button as a pill with
// an optional icon, the value as `text`, an optional dimmer `detail`, and with `chevron` a chevron (it
// opens a Menu). `dot`: a Theme.good dot before it (a player busy in the background). `active` and
// `menuOpen` light it in the accent (the view sets both). A click, Space or Enter (a held one once) emits
// `clicked`, with `chevron` `opened` too. A press takes no keyboard focus; the chip takes the press, so
// a row under it doesn't see the click. Too narrow for its text, the text elides and scrolls while
// hovered; the rest keeps its size.
T.Button {
    id: root

    property string detail: ""
    property bool chevron: opens
    // Sets `chevron`'s default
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

    // Enter clicks it (Space is Qt's); a held key clicks once, not at the repeat rate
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

    // A pointer press hides the focus ring (passive: the press stays the chip's)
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

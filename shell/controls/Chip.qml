pragma ComponentBehavior: Bound

import QtQuick

import qs.theme
import qs.widgets

// A value that opens a choice or names a mode (an output device, a screen): a
// pill at the control height (Theme.controlHeight) with an optional icon,
// the value as `text`, an optional dimmer `detail` after it (a Bluetooth
// output's battery) and, with `chevron`, a chevron: it opens a Menu. `dot`:
// a small dot before it in Theme.good (what it names is busy in the
// background: a media player playing that isn't the current one). `active`:
// lit in the accent while the thing it names is on; `menuOpen`: lit while
// its Menu is open (the view sets both). A click, Enter or Space emits
// `clicked` (a held key once), and with `chevron` `opened` after it (the
// view opens the Menu on it). Keyboard focus (a view gives it) shows the
// focus ring until the pointer clicks it. Disabled: dimmed, no hover. The
// tap grabs the press (WithinBounds), so a row under the chip doesn't see
// the click as its own. Narrower than its text (a layout's maximum width):
// the text elides at its end and scrolls while the pointer is on it (a
// ScrollingLabel, fit "name"); the rest keeps its size.
Rectangle {
    id: root

    readonly property string piece: "Chip"

    property string text
    property string detail: ""
    // An Icons path; "" for none
    property string icon: ""
    property bool chevron: opens
    // The name before `chevron`, kept for the views that still set it
    property bool opens: false
    property bool dot: false
    property bool active: false
    property bool menuOpen: false
    readonly property bool lit: active || menuOpen
    // Everything but the text, with the gaps around it
    readonly property real restWidth: (dot ? Theme.statusDotSmall + Theme.chipGap : 0) + (icon !== "" ? Theme.iconSmall + Theme.chipGap : 0) + (detail !== "" ? detailLabel.implicitWidth + Theme.chipGap : 0) + (chevron ? Theme.iconSmall + Theme.chipGap : 0)

    signal clicked
    signal opened

    // A click, from the pointer or a key
    function click(): void {
        clicked();
        if (chevron)
            opened();
    }

    implicitHeight: Theme.controlHeight
    implicitWidth: Math.ceil(label.implicitWidth) + restWidth + 2 * Theme.chipPadding
    radius: height / 2
    color: lit ? Theme.accentSoft : Theme.fill
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.checked: lit

    Keys.onPressed: event => {
        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Space)
            return;
        // A held key clicks once, not at the repeat rate
        event.accepted = true;
        if (event.isAutoRepeat)
            return;
        ring.keyUsed();
        click();
    }

    HoverFill {
        radius: root.radius
        pressed: tap.pressed
        shown: hover.hovered || tap.pressed
    }

    FocusRing {
        id: ring

        cornerRadius: root.radius
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        id: tap

        gesturePolicy: TapHandler.WithinBounds
        onTapped: {
            ring.pointerUsed();
            root.click();
        }
    }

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
            visible: root.icon !== ""
            width: Theme.iconSmall
            height: Theme.iconSmall
            path: root.icon !== "" ? root.icon : Icons.x
            color: label.color
        }

        ScrollingLabel {
            id: label

            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, Math.min(Math.ceil(implicitWidth), root.width - 2 * Theme.chipPadding - root.restWidth))
            fit: "name"
            // The pointer anywhere on the chip
            hot: hover.hovered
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
            path: Icons.chevronDown
            color: label.color
        }
    }
}

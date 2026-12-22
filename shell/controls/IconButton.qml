pragma ComponentBehavior: Bound

import QtQuick

import qs.theme
import qs.widgets

// A small round button with an icon, for repeated actions where a word
// would crowd (remove, mute, pin, a stepper's − and +). Quiet: only its
// glyph at rest; the disc (Theme.controlHeight) shows under the pointer and
// while pressed, and stays while it's lit (design "General rules" D). `name`
// says what it does (Accessible.name; no hover caption). `kind`: "plain"
// (the glyph in inkDim, ink under the pointer), "active" (lit: the accent
// disc and glyph, e.g. pinned) or "danger" (the glyph in bad, its disc
// badSoft under the pointer); `active` lights any kind, as "active" does.
// `pressed`: held down now (the Stepper repeats while it is).
// `confirm`: the first tap only arms it, and while `armed` it is a Button in
// the disc's place (its confirm look: the icon and confirmText in danger
// red, made only with `confirm`), which fires `clicked` on a second tap and
// disarms after Theme.confirmTimeout or when hidden; a view may set `armed`
// itself. The tap grabs the press (WithinBounds), so a row under it doesn't
// see the click as its own.
Rectangle {
    id: root

    readonly property string piece: "IconButton"

    // A Lucide name
    required property string icon
    property string name: ""
    // "secondary", the kind before the quiet one, still reads as "plain"
    property string kind: "plain"
    property bool active: false
    property bool confirm: false
    property string confirmText: ""
    // Kept in step with the Button's own: its timer and its hiding disarm it
    property bool armed: false
    readonly property bool lit: active || kind === "active"
    readonly property bool pressed: tap.pressed
    readonly property bool hovered: hover.hovered
    readonly property Button confirmButton: confirmLoader.item as Button

    signal clicked

    implicitWidth: armed && confirmButton ? confirmButton.implicitWidth : Theme.controlHeight
    implicitHeight: Theme.controlHeight
    radius: width / 2
    color: lit && !armed ? Theme.accentSoft : "transparent"
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.role: Accessible.Button
    Accessible.name: armed ? confirmText : name

    onArmedChanged: if (confirmButton)
        confirmButton.armed = armed

    HoverFill {
        radius: root.radius
        color: tap.pressed ? Theme.pressShade : root.kind === "danger" ? Theme.badSoft : Theme.lift
        shown: (hover.hovered || tap.pressed) && !root.armed
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        id: tap

        enabled: !root.armed
        gesturePolicy: TapHandler.WithinBounds
        onTapped: {
            if (root.confirm)
                root.armed = true;
            else
                root.clicked();
        }
    }

    Icon {
        anchors.centerIn: parent
        visible: !root.armed
        width: Theme.iconSmall
        height: Theme.iconSmall
        name: root.icon
        color: root.lit ? Theme.accentInk : root.kind === "danger" ? Theme.bad : hover.hovered && root.enabled ? Theme.ink : Theme.inkDim
    }

    Loader {
        id: confirmLoader

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        active: root.confirm

        sourceComponent: Button {
            id: button

            visible: button.armed
            icon: root.icon
            confirm: true
            confirmText: root.confirmText
            onArmedChanged: root.armed = button.armed
            onClicked: root.clicked()
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.theme
import qs.widgets

// A small round button with an icon (`icon.name`, a Lucide name), for
// repeated actions where a word would crowd (remove, mute, pin): Qt's
// button with our look. Quiet: only its glyph at rest; the disc
// (Theme.controlHeight) shows under the pointer and while pressed, and stays
// while it's lit (design "General rules" D). `name` says what it does
// (Accessible.name; no hover caption). `kind`: "plain" (the glyph in inkDim,
// ink under the pointer), "active" (lit: the accent disc and glyph, e.g.
// pinned) or "danger" (the glyph in bad, its disc badSoft under the
// pointer); `active` lights any kind, as "active" does. `confirm`: a click
// only arms it, and while `armed` it is a Button in the disc's place (its
// confirm look: the icon and confirmText in danger red, made only with
// `confirm`), whose click emits `confirmed`; it disarms after
// Theme.confirmTimeout or when hidden; a view may set `armed` itself. A
// press takes no keyboard focus; the button takes the press, so a row under
// it doesn't see the click as its own.
T.Button {
    id: root

    property string name: ""
    // "secondary", the kind before the quiet one, still reads as "plain"
    property string kind: "plain"
    property bool active: false
    property bool confirm: false
    property string confirmText: ""
    // Kept in step with the Button's own: its timer and its hiding disarm it
    property bool armed: false
    readonly property bool lit: active || kind === "active"
    readonly property Button confirmButton: confirmLoader.item as Button

    // A confirm button's click while armed (on the Button in its place)
    signal confirmed

    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    padding: 0
    implicitWidth: armed && confirmButton ? confirmButton.implicitWidth : Theme.controlHeight
    implicitHeight: Theme.controlHeight
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.name: armed ? confirmText : name

    onClicked: if (confirm)
        armed = true
    onArmedChanged: if (confirmButton)
        confirmButton.armed = armed

    background: Rectangle {
        radius: width / 2
        color: root.lit && !root.armed ? Theme.accentSoft : "transparent"

        HoverFill {
            radius: parent.radius
            color: root.pressed ? Theme.pressShade : root.kind === "danger" ? Theme.badSoft : Theme.lift
            shown: (root.hovered || root.pressed) && !root.armed
        }
    }

    contentItem: Item {
        Icon {
            anchors.centerIn: parent
            visible: !root.armed
            width: Theme.iconSmall
            height: Theme.iconSmall
            name: root.icon.name
            color: root.lit ? Theme.accentInk : root.kind === "danger" ? Theme.bad : root.hovered && root.enabled ? Theme.ink : Theme.inkDim
        }
    }

    Loader {
        id: confirmLoader

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        active: root.confirm

        sourceComponent: Button {
            id: button

            visible: button.armed
            icon.name: root.icon.name
            confirm: true
            confirmText: root.confirmText
            onArmedChanged: root.armed = button.armed
            onConfirmed: root.confirmed()
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.theme
import qs.ui.widgets

// A small round icon button for repeated actions (remove, mute, pin): only its glyph at rest, the disc under
// the pointer, pressed or lit. `name` is its Accessible.name. `kind`: "plain", "active" or "danger";
// `active` lights any kind. `confirm`: a click only arms it, and while `armed` a confirm Button takes the
// disc's place (its click emits `confirmed`); disarms after Theme.confirmTimeout or when hidden. A press
// takes no keyboard focus; the button takes the press, so a row under it doesn't see the click.
T.Button {
    id: root

    property string name: ""
    property string kind: "plain"
    property bool active: false
    property bool confirm: false
    property string confirmText: ""
    // Kept in step with the Button's own: its timer and its hiding disarm it
    property bool armed: false
    readonly property bool lit: active || kind === "active"
    // Its confirm Button stands in its place: the row size wherever it stands (Place.js)
    readonly property string place: "row"
    readonly property Button confirmButton: confirmLoader.item as Button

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
            color: root.pressed ? Theme.pressShade : root.kind === "danger" ? Theme.badSoft : Theme.hover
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

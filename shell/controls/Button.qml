pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T

import qs.theme
import qs.widgets

// A button: `text`, optionally after an icon (`icon.name`, a Lucide name); Qt's button with our look.
// `kind`: "secondary" (fill and hairline border), "primary" (accent fill; the one action a view exists
// for) or "danger". `confirm`: a click only arms it (danger look, confirmText) for Theme.confirmTimeout;
// a second click while armed emits `confirmed` (`clicked` comes with every click). Hiding disarms it; a
// view may set `armed`. The width fits the longer of text and confirmText, so arming never moves the
// layout. `size`: "row" (Theme.controlHeight) or "form" (Theme.formHeight). A press takes no keyboard
// focus; the button takes the press, so a row under it doesn't see the click.
T.Button {
    id: root

    property string kind: "secondary"
    property bool confirm: false
    property string confirmText: ""
    property bool armed: false
    property string size: "row"

    readonly property string look: armed ? "danger" : kind
    readonly property string shownText: armed && confirmText !== "" ? confirmText : text
    readonly property int iconSize: Theme.iconSmall

    // A confirm button's click while armed
    signal confirmed

    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    padding: 0
    implicitHeight: size === "form" ? Theme.formHeight : Theme.controlHeight
    implicitWidth: 2 * Theme.buttonPadding + (icon.name !== "" ? iconSize + Theme.buttonIconGap : 0) + Math.ceil(Math.max(textSize.advanceWidth, confirmSize.advanceWidth))
    opacity: enabled ? 1 : Theme.disabledOpacity

    Accessible.name: shownText

    onClicked: {
        if (!confirm)
            return;
        if (!armed) {
            armed = true;
            return;
        }
        armed = false;
        confirmed();
    }
    onVisibleChanged: if (!visible)
        armed = false

    Timer {
        running: root.armed
        interval: Theme.confirmTimeout
        onTriggered: root.armed = false
    }

    TextMetrics {
        id: textSize

        font: label.font
        text: root.text
    }

    TextMetrics {
        id: confirmSize

        font: label.font
        text: root.confirmText
    }

    background: Rectangle {
        radius: Theme.controlRadius
        color: root.look === "primary" ? Theme.accent : root.look === "danger" ? Theme.badSoft : Theme.fill
        border.width: 1
        border.color: root.look === "primary" ? Theme.accent : root.look === "danger" ? Theme.badBorder : Theme.fillStrong

        HoverFill {
            radius: parent.radius
            pressed: root.pressed
            shown: root.hovered || root.pressed
        }
    }

    contentItem: Item {
        Row {
            anchors.centerIn: parent
            spacing: Theme.buttonIconGap

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.icon.name !== ""
                width: root.iconSize
                height: root.iconSize
                name: root.icon.name !== "" ? root.icon.name : "x"
                color: label.color
            }

            Label {
                id: label

                anchors.verticalCenter: parent.verticalCenter
                text: root.shownText
                elide: Text.ElideNone
                color: root.look === "primary" ? Theme.inkOnAccent : root.look === "danger" ? Theme.bad : Theme.ink
                font.pixelSize: Theme.smallFontSize
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick

import qs.services
import qs.theme
import qs.ui.widgets

import "../lib/LockUnit.js" as LockUnit

// The lock's password field: a bullet per typed character and a caret ("Password" while empty), the Caps
// Lock glyph while on, the layout's short name with more than one layout. Checking: dimmed, the submitted
// length's bullets, no ring or caret, kept until the unlock once PAM accepted. Wrong: a bad ring and tint,
// two shakes. It shows what Lock holds; keys go to LockContent's hidden field. Sized in the lock surface's L.
Item {
    id: root

    // The Lock service, or LeaveCurtain's still copy of it
    property var source: Lock
    // L in px, the lock surface's
    readonly property real unit: LockUnit.of(root)

    readonly property string mode: source.state
    readonly property bool checking: mode === "verifying"
    readonly property bool wrong: mode === "wrong"
    // The buffer is empty while checked and after it was accepted
    readonly property int bullets: checking ? source.checking : source.length
    readonly property bool layouts: Compositor.layoutCount > 1
    readonly property bool caps: source.capsLock

    // The caret blinks only then
    property bool shown: true

    // The gallery calls it before a grab
    function restartBlink(): void {
        caret.on = true;
        blink.restart();
    }

    implicitWidth: Theme.lockPx(Theme.lockFieldWidth, unit)
    implicitHeight: Theme.lockPx(Theme.lockFieldHeight, unit)
    opacity: checking ? Theme.disabledOpacity : 1

    transform: Shake {
        id: shake

        distance: Theme.lockPx(Theme.lockShake, root.unit)
    }

    Connections {
        target: root.source

        function onStateChanged(): void {
            if (root.source.state === "wrong")
                shake.run();
        }
        function onLengthChanged(): void {
            root.restartBlink();
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.wrong ? Theme.badSoft : Theme.track
        border.width: root.checking ? 0 : Math.max(1, Theme.lockPx(Theme.lockFieldBorder, root.unit))
        border.color: root.wrong ? Theme.bad : Theme.accent
    }

    Label {
        id: text

        anchors.verticalCenter: parent.verticalCenter
        x: Theme.lockPx(Theme.lockFieldPadding, root.unit)
        width: Math.min(implicitWidth, side.x - x - Theme.lockPx(Theme.lockFieldPadding, root.unit))
        text: root.bullets > 0 ? "•".repeat(root.bullets) : "Password"
        role: root.bullets > 0 ? "lockBullets" : "lockBody"
        tone: root.bullets > 0 ? "" : "muted"
        elide: Text.ElideLeft
    }

    Rectangle {
        id: caret

        property bool on: true

        anchors.verticalCenter: parent.verticalCenter
        x: root.bullets > 0 ? text.x + text.width + Theme.lockCaretWidth : text.x
        width: Theme.lockCaretWidth
        height: text.font.pixelSize
        color: Theme.ink
        visible: on && !root.checking
    }

    Timer {
        id: blink

        // A full on-off cycle; 0: no blinking
        // qmllint disable missing-property
        interval: Qt.styleHints.cursorFlashTime / 2
        // qmllint enable missing-property
        repeat: true
        running: root.shown && interval > 0
        onTriggered: caret.on = !caret.on
    }

    Row {
        id: side

        anchors.verticalCenter: parent.verticalCenter
        x: parent.width - Theme.lockPx(Theme.lockFieldPadding, root.unit) - width
        spacing: Theme.lockPx(Theme.lockFieldPadding, root.unit) / 2

        Icon {
            objectName: "lockCaps"
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.lockPx(Theme.lockGlyphSize, root.unit)
            height: Theme.lockPx(Theme.lockGlyphSize, root.unit)
            visible: root.caps
            name: "keyboard"
            color: Theme.warn
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.layouts
            text: Compositor.layoutShort
            role: "lockCaption"
        }
    }
}

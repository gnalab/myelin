pragma ComponentBehavior: Bound

import QtQuick

import qs.services
import qs.theme
import qs.widgets

// The lock screen's password field: a pill with a bullet per typed character
// and a caret, "Password" while empty; at its end the Caps Lock glyph (warn)
// while it is on, then the layout's short name with more than one layout.
// Focused: an accent ring. Checking: dimmed, the submitted length's bullets,
// no ring, no caret; it stays so once PAM accepted, until the unlock. Wrong:
// a bad ring over a bad tint, two shakes. Sized in the lock's unit
// (`unit`, LockContent's L). It shows what Lock holds; the keys go to
// LockContent's hidden field.
Item {
    id: root

    // What it shows: the Lock service, or LeaveCurtain's still copy of it
    property var source: Lock
    // L in px
    property real unit: 18

    readonly property string mode: source.state
    readonly property bool checking: mode === "verifying"
    readonly property bool wrong: mode === "wrong"
    // The submitted password's length while it is checked and after it
    // was accepted (the buffer is empty then)
    readonly property int bullets: checking ? source.checking : source.length
    readonly property bool layouts: Compositor.layoutCount > 1
    readonly property bool caps: source.capsLock

    // On screen (the caret blinks only then)
    property bool shown: true

    // `n` L in whole px
    function l(n: real): int {
        return Math.round(n * unit);
    }

    // The caret shows from now (the gallery calls it before a grab)
    function restartBlink(): void {
        caret.on = true;
        blink.restart();
    }

    implicitWidth: l(Theme.lockFieldWidth)
    implicitHeight: l(Theme.lockFieldHeight)
    opacity: checking ? Theme.disabledOpacity : 1

    transform: Shake {
        id: shake

        distance: root.l(Theme.lockShake)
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
        border.width: root.checking ? 0 : Math.max(1, root.l(Theme.lockFieldBorder))
        border.color: root.wrong ? Theme.bad : Theme.accent
    }

    Label {
        id: text

        anchors.verticalCenter: parent.verticalCenter
        x: root.l(Theme.lockFieldPadding)
        width: Math.min(implicitWidth, side.x - x - root.l(Theme.lockFieldPadding))
        text: root.bullets > 0 ? "•".repeat(root.bullets) : "Password"
        color: root.bullets === 0 ? Theme.inkMuted : Theme.ink
        elide: Text.ElideLeft
        font.pixelSize: root.l(Theme.lockTextSize)
        font.letterSpacing: root.bullets > 0 ? root.l(Theme.lockBulletSpacing) : 0
    }

    // After the bullets, before the placeholder
    Rectangle {
        id: caret

        property bool on: true

        anchors.verticalCenter: parent.verticalCenter
        x: root.bullets > 0 ? text.x + text.width + Theme.lockCaretWidth : text.x
        width: Theme.lockCaretWidth
        height: root.l(Theme.lockTextSize)
        color: Theme.ink
        visible: on && !root.checking
    }

    Timer {
        id: blink

        // The platform's blink (a full on-off cycle); 0: no blinking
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
        x: parent.width - root.l(Theme.lockFieldPadding) - width
        spacing: root.l(Theme.lockFieldPadding) / 2

        Icon {
            objectName: "lockCaps"
            anchors.verticalCenter: parent.verticalCenter
            width: root.l(Theme.lockGlyphSize)
            height: root.l(Theme.lockGlyphSize)
            visible: root.caps
            path: Icons.keyboard
            color: Theme.warn
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.layouts
            text: Compositor.layoutShort
            color: Theme.inkDim
            font.pixelSize: root.l(Theme.lockLayoutSize)
            font.weight: Font.Bold
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick

import qs.services
import qs.theme
import qs.widgets

// One monitor's lock screen: the background (lock.background), a hidden text
// field that takes the keyboard, and on the main monitor the face. Every
// monitor's field feeds the one Lock.buffer, so typing works on whichever
// monitor has the keyboard (niri gives it to the lock surface under the
// cursor).
//
// The face is GDM's layout: at rest the clock and the date; a key (already
// typed) or a click brings up the prompt (Lock.prompt): the clock shrinks and
// moves up, the picture and the name fade in, then the field; without
// lock.clock the prompt is always up. Under the field one line, for what
// only words can say: PAM's message, else a wrong password, else the check
// running ("Checking"). Caps Lock is said once, by the field's glyph. The
// line keeps its room when empty, and the column is placed by that one
// line's height, so nothing moves as a message comes, goes or wraps (a long
// one grows downward).
//
// Sized in L, the lock's own unit: this item's height (its screen's) / 60;
// Theme's lock sizes are multiples of it. island.scale and fonts.size don't
// reach the lock.
//
// The field is a real TextInput, so dead keys and compose sequences work
// (they arrive as input-method text, not as key events with text). It never
// shows anything (NoEcho, transparent) and tells the input method the text is
// sensitive. Tab switches the keyboard layout (with more than one). Painted at
// once (no loaders, no async work on the default path): niri waits at most a
// second for every lock surface.
Item {
    id: root

    // The monitor's output name, for the wallpaper background
    property string output: ""
    // The face here
    property bool main: false
    // What it shows: the Lock service, or LeaveCurtain's still copy of it
    property var source: Lock
    // Takes keys and clicks (not in LeaveCurtain)
    property bool interactive: true

    // L in px: the screen's height / 60
    readonly property real unit: height / 60
    readonly property bool clock: Settings.values.lock.clock
    // The prompt is up
    readonly property bool prompted: source.prompt || !clock

    // The line under the field: [text, colour]
    readonly property var line: {
        if (source.message !== "")
            return [source.message, source.messageIsError ? Theme.bad : Theme.inkDim];
        if (source.state === "wrong")
            return ["Wrong password", Theme.bad];
        if (source.state === "verifying")
            return ["Checking", Theme.inkDim];
        return ["", Theme.inkDim];
    }

    // `n` L in whole px
    function l(n: real): int {
        return Math.round(n * unit);
    }

    LockBackground {
        anchors.fill: parent
        output: root.output
    }

    TextInput {
        id: input

        width: 1
        height: 1
        opacity: 0
        enabled: root.interactive
        focus: root.interactive
        // Nothing to type while PAM checks or after it accepted
        readOnly: Lock.state === "verifying"
        echoMode: TextInput.NoEcho
        cursorVisible: false
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhHiddenText | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase

        onTextChanged: Lock.input(text)

        // Any key wakes the prompt; the key itself still types. The Caps
        // Lock key, down or up, has the LEDs read again (its LED follows)
        Keys.onPressed: event => {
            Lock.wake();
            if (event.key === Qt.Key_CapsLock)
                Lock.readCapsLock();
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                Lock.submit();
                event.accepted = true;
            } else if (event.key === Qt.Key_Escape) {
                Lock.clear();
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                // Kept here either way: the focus must not move on
                if (Compositor.layoutCount > 1)
                    Compositor.switchLayout(1);
                event.accepted = true;
            }
        }

        Keys.onReleased: event => {
            if (event.key === Qt.Key_CapsLock)
                Lock.readCapsLock();
        }

        Component.onCompleted: {
            if (!root.interactive)
                return;
            text = Lock.buffer;
            forceActiveFocus();
        }
    }

    // What another monitor's field typed, and the clears on Enter and Escape
    Connections {
        target: root.interactive ? Lock : null

        function onBufferChanged(): void {
            if (input.text !== Lock.buffer)
                input.text = Lock.buffer;
        }
    }

    // A click wakes the prompt and must not take the focus from the field
    MouseArea {
        anchors.fill: parent
        enabled: root.interactive
        onClicked: {
            Lock.wake();
            input.forceActiveFocus();
        }
    }

    Item {
        id: face

        anchors.fill: parent
        visible: root.main

        // The column's middle: a little above the screen's
        readonly property real middle: height / 2 - root.l(Theme.lockRaise)
        // The prompt's column: the clock (in its prompt size) and the date,
        // the picture, the name, the field and the line's room (one line,
        // however many it shows)
        readonly property real promptClockHeight: root.clock ? promptMetrics.height + date.implicitHeight + root.l(Theme.lockAvatarGap) : 0
        readonly property real promptHeight: promptClockHeight + who.implicitHeight + root.l(Theme.lockFieldGap) + field.height + root.l(Theme.lockLineGap) + root.l(Theme.lockLineHeight)

        // 0 at rest, 1 with the prompt up; the clock's size and top follow
        // it. Animated only on a change of root.prompted (set without a
        // binding: a binding would jump to the end before the animation
        // starts)
        property real progress: 0
        readonly property real restTop: middle - (restMetrics.height + date.implicitHeight) / 2
        readonly property real promptTop: middle - promptHeight / 2
        readonly property real clockPx: root.l(Theme.lockClockSize) + progress * (root.l(Theme.lockPromptClockSize) - root.l(Theme.lockClockSize))
        readonly property real clockY: restTop + progress * (promptTop - restTop)

        Component.onCompleted: {
            progress = root.prompted ? 1 : 0;
            who.opacity = progress;
            entry.opacity = progress;
        }

        Connections {
            target: root

            function onPromptedChanged(): void {
                promptMotion.to = root.prompted ? 1 : 0;
                promptMotion.restart();
                if (root.prompted) {
                    leave.stop();
                    arrive.restart();
                } else {
                    arrive.stop();
                    leave.restart();
                }
            }
        }

        NumberAnimation {
            id: promptMotion

            target: face
            property: "progress"
            duration: Theme.lockPrompt
            easing.type: Theme.lockPromptEasing
        }

        // The picture and the name, then the field
        ParallelAnimation {
            id: arrive

            SequentialAnimation {
                PauseAnimation {
                    duration: Theme.contentDelay
                }
                NumberAnimation {
                    target: who
                    property: "opacity"
                    to: 1
                    duration: Theme.fadeInDuration
                }
            }
            SequentialAnimation {
                PauseAnimation {
                    duration: 2 * Theme.contentDelay
                }
                NumberAnimation {
                    target: entry
                    property: "opacity"
                    to: 1
                    duration: Theme.fadeInDuration
                }
            }
        }

        ParallelAnimation {
            id: leave

            NumberAnimation {
                target: who
                property: "opacity"
                to: 0
                duration: Theme.fadeOutDuration
            }
            NumberAnimation {
                target: entry
                property: "opacity"
                to: 0
                duration: Theme.fadeOutDuration
            }
        }

        FontMetrics {
            id: restMetrics

            font.family: Theme.font
            font.pixelSize: root.l(Theme.lockClockSize)
            font.weight: Font.Bold
        }

        FontMetrics {
            id: promptMetrics

            font.family: Theme.font
            font.pixelSize: root.l(Theme.lockPromptClockSize)
            font.weight: Font.Bold
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: face.clockY
            visible: root.clock

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Clock.time
                tabular: true
                font.pixelSize: Math.round(face.clockPx)
                font.weight: Font.Bold
            }

            Label {
                id: date

                anchors.horizontalCenter: parent.horizontalCenter
                text: Clock.longDate
                font.pixelSize: root.l(Theme.lockDateSize)
                font.weight: Font.DemiBold
            }
        }

        Column {
            id: prompt

            anchors.horizontalCenter: parent.horizontalCenter
            y: face.promptTop + face.promptClockHeight
            visible: root.prompted || leave.running

            Column {
                id: who

                anchors.horizontalCenter: parent.horizontalCenter
                spacing: root.l(Theme.lockNameGap)

                // The user's picture (AccountsService's or ~/.face) over
                // their initial on the accent disc, in the round
                Picture {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.l(Theme.lockAvatarSize)
                    height: root.l(Theme.lockAvatarSize)
                    size: "person"
                    source: Account.picture !== "" ? "file://" + Account.picture : ""
                    // Its first character, a whole code point
                    initial: (Array.from(Account.name)[0] ?? "").toUpperCase()
                    initialSize: root.l(Theme.lockInitialSize)
                }

                // Elides at the field's width: the lock has no pointer to
                // scroll it
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(implicitWidth, root.l(Theme.lockFieldWidth))
                    text: Account.name
                    font.pixelSize: root.l(Theme.lockNameSize)
                    font.weight: Font.Bold
                }
            }

            Column {
                id: entry

                anchors.horizontalCenter: parent.horizontalCenter
                topPadding: root.l(Theme.lockFieldGap)
                spacing: root.l(Theme.lockLineGap)

                LockField {
                    id: field

                    anchors.horizontalCenter: parent.horizontalCenter
                    source: root.source
                    unit: root.unit
                    shown: face.visible && root.prompted && root.interactive
                }

                // " " keeps the line's height while it is empty
                Label {
                    id: message

                    objectName: "lockLine"
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(implicitWidth, root.l(Theme.lockLineWidth), root.width - 2 * root.l(Theme.lockFieldPadding))
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    text: root.line[0] !== "" ? root.line[0] : " "
                    color: root.line[1]
                    font.pixelSize: root.l(Theme.lockLineSize)
                    lineHeightMode: Text.FixedHeight
                    lineHeight: root.l(Theme.lockLineHeight)
                }
            }
        }
    }
}

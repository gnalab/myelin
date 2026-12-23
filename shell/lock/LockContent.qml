pragma ComponentBehavior: Bound

import QtQuick

import qs.lib
import qs.services
import qs.theme
import qs.widgets

// One monitor's lock screen: the background, a hidden field that takes the keyboard, and on the main
// monitor the face (GDM's layout: clock and date at rest; a key or click brings up the prompt). Every
// monitor's field feeds Lock.buffer, so typing works wherever niri gives the keyboard (the surface under the
// cursor). The line under the field keeps its room when empty, so nothing moves as a message comes or goes.
// Sized in L (screen height / 84 x lock.scale). The field is a real TextInput, so dead keys and compose work; it shows
// nothing (NoEcho, transparent) and marks the text sensitive. Painted at once (no loaders, no async work on
// the default path): niri waits at most a second for every lock surface.
Item {
    id: root

    // For the wallpaper background
    property string output: ""
    // The face here
    property bool main: false
    // The Lock service, or LeaveCurtain's still copy of it
    property var source: Lock
    // Takes keys and clicks (not in LeaveCurtain)
    property bool interactive: true

    readonly property real unit: height / 84 * Settings.values.lock.scale
    readonly property bool clock: Settings.values.lock.clock
    readonly property bool prompted: source.prompt || !clock

    // [text, colour]: PAM's message, else a wrong password, else "Checking"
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

        // Any key wakes the prompt and still types. Caps Lock, down or up, has the LEDs read again.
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

    // Another monitor's field typed, or cleared on Enter and Escape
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

        readonly property real middle: height / 2 - root.l(Theme.lockRaise)
        // Clock (prompt size), date, picture, name, field and the line's room (one line, however many it shows)
        readonly property real promptClockHeight: root.clock ? promptMetrics.height + date.implicitHeight + root.l(Theme.lockAvatarGap) : 0
        readonly property real promptHeight: promptClockHeight + who.implicitHeight + root.l(Theme.lockFieldGap) + field.height + root.l(Theme.lockLineGap) + root.l(Theme.lockLineHeight)

        // 0 at rest, 1 prompted. Set (not bound) and animated on a change of root.prompted: a binding would
        // jump to the end before the animation starts.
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

                // AccountsService's picture or ~/.face over the initial on the accent disc
                Picture {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.l(Theme.lockAvatarSize)
                    height: root.l(Theme.lockAvatarSize)
                    size: "person"
                    source: Paths.url(Account.picture)
                    // A whole code point
                    initial: (Array.from(Account.name)[0] ?? "").toUpperCase()
                    initialSize: root.l(Theme.lockInitialSize)
                }

                // Elides: the lock has no pointer to scroll it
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

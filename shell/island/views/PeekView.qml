pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.patterns
import qs.registry
import qs.theme
import qs.widgets

// Peek: one row with only what changed, shown for a moment instead of the
// bar. It hangs from the top edge like the rest notch.
//
// A level peek (a level kind of the registry, registry/PeekKinds.qml): an
// icon, the level as a slider and its value; a repeat key moves the fill in
// place. Muted: a grey fill and "Muted". A status peek has the same shape
// with text in place of the slider and a value after it ("WH-1000XM4 · now
// playing here"). Its PeekSpec's `present` gives the icon, the level or the
// text and the value from the event's data, and which of text and value is
// a fixed label: it drops first when the two don't fit ("Keyboard layout",
// "now playing here"), then the name elides.
//
// A wide peek (a wide kind of the registry), one shape, one slot: a lead
// (NotificationIcon: a picture, else an app's icon, else a glyph for its
// kind), two lines and a right slot, the only part that changes. Its
// content (PeekContent, loaded from PeekSpec.content: a module's, e.g. the
// notifications module's NotificationPeek) gives the lead and the two lines
// and fills the right slot; controls there that take clicks are armed here
// (they wait until the peek has been fully in for the content's armDelay).
// A slot that would leave the first line fewer than three words beside it
// (a content with slotWraps: a notification's long actions) takes a line of
// its own under the two lines, at the text column, and the peek grows by
// that line (slotBelow).
//
// The pointer: on it the peek waits (Island holds it) and takes no focus; it
// grows only by the line a content's long actions take (slotBelow). A click
// goes to the content (a notification's action); one it leaves opens what the
// kind's PeekSpec opens (before the content is armed the click does nothing;
// one that opens nothing ends). Scrolling up or a middle click dismisses it
// to the history; scrolling down does nothing. A right-click goes to the
// content (a notification is dismissed, out of the history too), then ends
// the peek.
//
// IslandBody has two of these (IslandState.peekSlot): this one follows
// IslandState's peek while its slot is the one in use, and keeps what it
// showed while it fades out.
IslandView {
    id: root

    // 0 or 1: which of IslandBody's peek views this is
    required property int slot

    attached: true

    // What it shows (IslandState.peekKind, peekData)
    property string kind: ""
    property var info: ({})

    Binding {
        target: root
        property: "kind"
        value: IslandState.peekKind
        when: IslandState.peekSlot === root.slot
        restoreMode: Binding.RestoreNone
    }
    Binding {
        target: root
        property: "info"
        value: IslandState.peekData
        when: IslandState.peekSlot === root.slot
        restoreMode: Binding.RestoreNone
    }

    // Its kind's PeekSpec
    readonly property PeekSpec spec: PeekKinds.byKind(kind)
    readonly property bool isLevel: spec?.shape === "level"
    readonly property bool isStatus: spec?.shape === "status"
    readonly property bool wide: IslandState.widePeeks.includes(kind)
    // A level or status peek's look: what its PeekSpec.present makes of the
    // data (the fields: see there)
    readonly property var look: isLevel || isStatus ? PeekKinds.look(kind, info) : ({})
    // Left and right of the row
    readonly property int padding: wide ? Theme.notificationPeekPadding : Theme.peekPadding
    // The right slot goes under the two lines: beside them it would leave
    // the first line less than its first three words (see above)
    readonly property bool slotBelow: wide && (content?.slotWraps ?? false) && content.present && content.slotShown && implicitWidth - 2 * padding - Theme.peekIconSize - 2 * wideRow.columnSpacing - Math.ceil(contentLoader.implicitWidth) < Math.ceil(threeWords.advanceWidth)

    // A wide kind's content (PeekSpec.content), null for the others
    readonly property PeekContent content: contentLoader.item as PeekContent
    // Its controls take clicks: the peek has been fully in for the
    // content's armDelay with the same armKey (a new key or kind starts the
    // wait again); until then they show disabled
    property bool armed: false
    readonly property string armedFor: (content?.takesClicks ?? false) && active && opacity === 1 ? content.armKey : ""

    onArmedForChanged: {
        armed = false;
        if (armedFor !== "") {
            armTimer.interval = content.armDelay;
            armTimer.restart();
        } else {
            armTimer.stop();
        }
    }

    Timer {
        id: armTimer

        onTriggered: root.armed = true
    }

    // The path of the look's icon; a name that is none in theme/Icons.qml
    // shows nothing (Peeks warns about it)
    function iconPath(): string {
        const path = isLevel || isStatus ? Icons[String(look.icon ?? "")] : undefined;
        return typeof path === "string" ? path : "";
    }

    // The two lines: the content's (empty for one gone while its peek fades
    // out)
    function title(): string {
        return content ? content.title : "";
    }

    function line(): string {
        return content ? content.line : "";
    }

    // The first `n` words of `text`
    function firstWords(text: string, n: int): string {
        return text.trim().split(/\s+/).slice(0, n).join(" ");
    }

    // A click before the content's controls are armed was meant for what was
    // there before: it does nothing
    function clicked(): void {
        if ((content?.takesClicks ?? false) && !armed)
            return;
        if (content === null || !content.clicked())
            IslandState.openPeekTarget("");
    }

    function rightClicked(): void {
        if (content)
            content.rightClicked();
        IslandState.closeWith("dismissed");
    }

    // Ends the peek; a notification stays in the history (the summary's
    // stay there too: the notifications module's NotificationSource)
    function dismissToHistory(): void {
        IslandState.closeWith("dismissed");
    }

    // Wheel angle up not yet turned into a dismiss (touchpads send small
    // steps): one notch (120) up dismisses; down takes back what came up
    property real wheelRest: 0

    onInfoChanged: wheelRest = 0

    function wheel(event: var): void {
        // The direction the wheel or the fingers moved: with natural
        // scrolling the deltas come inverted
        const up = event.inverted ? -event.angleDelta.y : event.angleDelta.y;
        wheelRest = Math.max(0, wheelRest + up);
        if (wheelRest >= 120) {
            wheelRest = 0;
            dismissToHistory();
        }
    }

    implicitWidth: wide ? Theme.notificationPeekWidth : Theme.peekWidth
    implicitHeight: wide ? Theme.notificationPeekHeight + (slotBelow ? contentLoader.implicitHeight + wideRow.rowSpacing : 0) : Theme.peekHeight
    radius: wide ? Theme.notificationPeekRadius : Theme.peekRadius

    HoverHandler {
        id: hover
    }

    TapHandler {
        onTapped: root.clicked()
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: root.rightClicked()
    }

    TapHandler {
        acceptedButtons: Qt.MiddleButton
        onTapped: root.dismissToHistory()
    }

    WheelHandler {
        target: null
        onWheel: event => root.wheel(event)
    }

    // A level: shown, not moved here (a click goes to the peek: it opens
    // what its PeekSpec names). Status: text in place of the slider.
    LevelRow {
        id: levelRow

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.padding
        anchors.rightMargin: root.padding
        anchors.verticalCenter: parent.verticalCenter
        visible: root.isLevel || root.isStatus
        enabled: false
        icon: root.iconPath()
        value: root.isLevel ? root.look.value ?? 0 : 0
        muted: root.look.muted === true
        text: root.isStatus ? root.look.text ?? "" : ""
        textFit: root.look.textFit ?? "name"
        valueFit: root.look.valueFit ?? "name"
        // Only once it shows: a new peek's level is there at once
        animated: root.active && root.opacity === 1
    }

    Binding {
        target: levelRow
        property: "valueText"
        value: root.look.value ?? ""
        when: root.isStatus
    }

    // The first line's first three words, the least it keeps beside the
    // slot
    TextMetrics {
        id: threeWords

        font.family: Theme.font
        font.pixelSize: Theme.smallFontSize
        font.weight: Font.DemiBold
        text: root.firstWords(root.title(), 3)
    }

    // A wide kind: lead, two lines, right slot (or the slot on a line of its
    // own under the lines)
    GridLayout {
        id: wideRow

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.padding
        anchors.rightMargin: root.padding
        anchors.verticalCenter: parent.verticalCenter
        visible: root.wide
        columns: 3
        columnSpacing: Theme.rowPadding
        rowSpacing: Theme.gap

        NotificationIcon {
            Layout.row: 0
            Layout.column: 0
            // Not the bell for content gone while its peek fades out
            opacity: root.content?.present ?? false ? 1 : 0
            size: Theme.peekIconSize
            radius: Theme.peekPictureRadius
            image: root.content?.leadImage ?? ""
            icon: root.content?.leadIcon ?? ""
            app: root.content?.leadApp ?? ""
        }

        ColumnLayout {
            Layout.row: 0
            Layout.column: 1
            Layout.fillWidth: true
            spacing: 1

            Label {
                Layout.fillWidth: true
                text: root.title()
                color: root.content?.titleColor ?? Theme.ink
                tabular: root.content?.tabularTitle ?? false
                font.pixelSize: Theme.smallFontSize
                font.weight: Font.DemiBold
                textFormat: Text.PlainText
            }

            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.line()
                color: Theme.inkDim
                tabular: root.content?.tabular ?? false
                font.pixelSize: Theme.tinyFontSize
                textFormat: root.content?.richLine ? Text.StyledText : Text.PlainText
            }
        }

        // The right slot: the content's controls (armed: see above), left
        // out while it has nothing to show. Synchronous: the content is
        // there as soon as the kind is.
        Loader {
            id: contentLoader

            Layout.row: root.slotBelow ? 1 : 0
            Layout.column: root.slotBelow ? 1 : 2
            Layout.alignment: root.slotBelow ? Qt.AlignLeft | Qt.AlignVCenter : Qt.AlignVCenter
            source: root.spec?.content ?? ""
            visible: (root.content?.present ?? false) && root.content.slotShown
            enabled: !(root.content?.takesClicks ?? false) || root.armed
        }
    }

    // What the content shows, and the pointer on the peek
    Binding {
        target: root.content
        property: "info"
        value: root.info
    }
    Binding {
        target: root.content
        property: "hovered"
        value: hover.hovered
    }
    Binding {
        target: root.content
        property: "below"
        value: root.slotBelow
    }
}

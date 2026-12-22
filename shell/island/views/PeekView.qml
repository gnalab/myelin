pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.island
import qs.patterns
import qs.registry
import qs.theme
import qs.widgets

// Peek: one row with only what changed, shown for a moment in place of the
// bar. A level or status peek shows what its PeekSpec.present makes of the
// event's data; a wide peek shows its content (PeekContent: lead, two lines,
// right slot). The pointer holds the peek; a click goes to the content, else
// opens what the PeekSpec opens; scroll up or middle click dismisses.
// IslandBody has two of these (IslandState.peekSlot), so one fades out
// while the other comes in.
IslandView {
    id: root

    required property int slot

    attached: true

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

    readonly property PeekSpec spec: PeekKinds.byKind(kind)
    readonly property bool isLevel: spec?.shape === "level"
    readonly property bool isStatus: spec?.shape === "status"
    readonly property bool wide: IslandState.widePeeks.includes(kind)
    readonly property var look: isLevel || isStatus ? PeekKinds.look(kind, info) : ({})
    readonly property int padding: wide ? Theme.notificationPeekPadding : Theme.peekPadding
    // The right slot goes under the two lines: beside them the first line would
    // keep fewer than three words
    readonly property bool slotBelow: wide && (content?.slotWraps ?? false) && content.present && content.slotShown && implicitWidth - 2 * padding - Theme.peekIconSize - 2 * wideRow.columnSpacing - Math.ceil(contentLoader.implicitWidth) < Math.ceil(threeWords.advanceWidth)

    readonly property PeekContent content: contentLoader.item as PeekContent
    // Its controls take clicks once the peek has been fully in for the content's
    // armDelay with the same armKey; until then they show disabled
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

    function iconName(): string {
        return isLevel || isStatus ? String(look.icon ?? "") : "";
    }

    function title(): string {
        return content ? content.title : "";
    }

    function line(): string {
        return content ? content.line : "";
    }

    function firstWords(text: string, n: int): string {
        return text.trim().split(/\s+/).slice(0, n).join(" ");
    }

    // A click before the controls are armed was meant for what was there before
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

    // Ends the peek; a notification stays in the history
    function dismissToHistory(): void {
        IslandState.closeWith("dismissed");
    }

    // Wheel angle not yet turned into a dismiss (touchpads send small steps):
    // one notch (120) up dismisses
    property real wheelRest: 0

    onInfoChanged: wheelRest = 0

    function wheel(event: var): void {
        // With natural scrolling the deltas come inverted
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

    LevelRow {
        id: levelRow

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.padding
        anchors.rightMargin: root.padding
        anchors.verticalCenter: parent.verticalCenter
        visible: root.isLevel || root.isStatus
        enabled: false
        icon: root.iconName()
        value: root.isLevel ? root.look.value ?? 0 : 0
        muted: root.look.muted === true
        text: root.isStatus ? root.look.text ?? "" : ""
        textFit: root.look.textFit ?? "name"
        valueFit: root.look.valueFit ?? "name"
        animated: root.active && root.opacity === 1
    }

    Binding {
        target: levelRow
        property: "valueText"
        value: root.look.value ?? ""
        when: root.isStatus
    }

    TextMetrics {
        id: threeWords

        font.family: Theme.font
        font.pixelSize: Theme.smallFontSize
        font.weight: Font.DemiBold
        text: root.firstWords(root.title(), 3)
    }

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

        // Left out while it has nothing to show. Synchronous: the content is there
        // as soon as the kind is.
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

pragma ComponentBehavior: Bound

import QtQuick

import qs.island
import qs.lib
import qs.ui.patterns
import qs.registry
import qs.theme
import qs.ui.widgets

// Peek: a sheet holding one row with only what changed, shown for a moment in place of the bar. A level or
// status peek is a LevelRow showing its PeekSpec.present; a wide peek a two-line ItemRow from its content
// (PeekContent): the lead, the two lines, the content's controls in the row's end slot, on the row's own line
// under the texts when beside them the title would keep fewer than three words (`slotWraps`). The sheet is as
// high as its row and adds no padding; its radius is the panel's. The row neither lights nor takes a click: the
// pointer holds the peek, a click goes to the content, else opens what the PeekSpec opens; scroll up or middle
// click dismisses. IslandBody has two, so one fades out while the other comes in.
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
    // The row it holds
    readonly property Item row: wide ? wideRow : levelRow
    // The content on its own line under the texts
    readonly property bool slotBelow: wideRow.endBelow

    readonly property PeekContent content: contentLoader.item as PeekContent
    // Until then the controls show disabled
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

    // A notification stays in the history
    function dismissToHistory(): void {
        IslandState.closeWith("dismissed");
    }

    // One notch up dismisses (a touchpad's small steps add up; natural scrolling counts the fingers' way)
    WheelSteps {
        id: wheelSteps

        interval: 0
    }

    onInfoChanged: wheelSteps.sum = 0

    function wheel(event: var): void {
        if (wheelSteps.step(event) < 0)
            dismissToHistory();
    }

    implicitWidth: wide ? Theme.notificationPeekWidth : Theme.peekWidth
    implicitHeight: row.implicitHeight
    radius: Theme.panelRadius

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
        anchors.top: parent.top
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

    ItemRow {
        id: wideRow

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        visible: root.wide
        lines: 2
        clickable: false
        title: root.content?.title ?? ""
        titleTone: root.content?.titleTone ?? ""
        titleTabular: root.content?.tabularTitle ?? false
        subtitle: root.content?.line ?? ""
        subtitleColor: Theme.inkDim
        subtitleStyled: root.content?.richLine ?? false
        subtitleTabular: root.content?.tabular ?? false
        end: contentLoader
        endWraps: root.content?.slotWraps ?? false

        lead: NotificationIcon {
            opacity: root.content?.present ?? false ? 1 : 0
            image: root.content?.leadImage ?? ""
            icon: root.content?.leadIcon ?? ""
            app: root.content?.leadApp ?? ""
        }
    }

    // Left out while it has nothing to show (the row places it). Synchronous: the content is there as soon as
    // the kind is.
    Loader {
        id: contentLoader

        source: root.spec?.content ?? ""
        visible: (root.content?.present ?? false) && root.content.slotShown
        enabled: !(root.content?.takesClicks ?? false) || root.armed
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

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.controls
import qs.lib
import qs.theme
import qs.widgets

// A row in a panel list: `lead` in the lead column, `title`, `subtitle` (two lines), `tag` after the
// title, muted `detail`, `trailing` values and `actions` (shown in the trailing place while hovered or
// `selected`). Short of room the detail shrinks to Theme.rowDetailShare, then the title elides. *Matches:
// [start, end) ranges lit in accentInk. `expanded`: the first line stays, the title wraps and `media`
// shows under it with the subtitle as caption. Hover lights it only when `clickable` or with actions;
// controls in the row keep their own press. `action`: a list's closing "+ ..." row.
// Named ItemRow, not Row: a view importing qs.patterns would get it in place of QtQuick's Row.
Rectangle {
    id: root

    property string title: ""
    property string subtitle: ""
    property color subtitleColor: Theme.inkMuted
    property string detail: ""
    property var titleMatches: []
    property var subtitleMatches: []
    property var detailMatches: []
    property int titleElide: Text.ElideRight
    property bool selected: false
    property bool actionsOnSelect: true
    property bool expanded: false
    property bool clickable: true
    property bool action: false
    property bool muted: false
    property bool mono: false
    property bool subtitleMono: false
    property bool mark: false
    property alias lead: leadItems.data
    // Made only while expanded
    property Component media: null
    property alias tag: tagRow.data
    property alias trailing: trailingRow.data
    property alias actions: actionsRow.data

    readonly property bool hovered: hover.hovered
    // Some action is there to show (RowLayout skips hidden items)
    readonly property bool hasActions: actionsRow.implicitWidth > 0
    readonly property bool showActions: hasActions && (hover.hovered || actionsOnSelect && selected)
    // In a list whose selection follows the pointer (HoverSelect): the selection is the only highlight
    property bool hoverSelects: false
    // The hover fill shows: the pointer is on it, it does something, and the selection doesn't follow it
    readonly property bool hoverShown: hover.hovered && !hoverSelects && (clickable || hasActions)
    // Expanded and wider than a line; by widths, since lineCount depends on the line height it sets
    readonly property bool titleWraps: expanded && Math.ceil(titleLabel.implicitWidth) > titleLabel.width
    // The row grows under its first line; one that still fits a line keeps its height
    readonly property bool tall: titleWraps || mediaBox.active
    // A lead glyph's colour: the accent, muted with the title
    readonly property color ink: muted ? Theme.inkMuted : Theme.accentInk
    property bool flashing: false

    // Closed height: one or two lines, or the lead with Theme.rowInset above and below
    readonly property real closedHeight: Math.max(subtitle !== "" ? Theme.rowHeightTall : Theme.rowHeight, leadBox.implicitHeight + 2 * Theme.rowInset)
    // The text column's closed height: the title on one line, the subtitle
    readonly property real closedTextsHeight: Math.max(title !== "" ? oneLine.implicitHeight : 0, tagRow.implicitHeight, mark ? Theme.markSize : 0) + (subtitle !== "" ? texts.spacing + subtitleLabel.implicitHeight : 0)

    // Its text's width while the title fits, else shrunk down to Theme.rowDetailShare of the row. From
    // implicit widths only, so it never depends on itself.
    readonly property int detailWidth: {
        if (detail === "")
            return 0;
        const natural = Math.ceil(detailLabel.implicitWidth);
        const others = (leadBox.visible ? leadBox.implicitWidth + line.spacing : 0) + ends.implicitWidth + line.spacing;
        const titleNeeds = Math.ceil(titleLabel.implicitWidth) + (tagRow.implicitWidth > 0 ? Theme.gap + tagRow.implicitWidth : 0);
        const room = width - 2 * Theme.rowPadding - others - line.spacing;
        return Math.min(natural, Math.max(Math.min(natural, Math.floor(Theme.rowDetailShare * width)), room - titleNeeds));
    }

    signal clicked
    signal secondaryClicked(int button)
    signal flashed

    function flash(): void {
        flashing = true;
        flashTimer.restart();
    }

    // `text` escaped as StyledText with the [start, end) `ranges` in accentInk
    function marked(text: string, ranges: var): string {
        const sorted = Array.from(ranges).slice().sort((a, b) => a[0] - b[0]);
        let out = "";
        let at = 0;
        for (const r of sorted) {
            const from = Math.max(at, r[0]);
            const to = Math.min(text.length, r[1]);
            if (to <= from)
                continue;
            out += Markup.escaped(text.substring(at, from)) + `<font color="${Theme.accentInk}">` + Markup.escaped(text.substring(from, to)) + "</font>";
            at = to;
        }
        return out + Markup.escaped(text.substring(at));
    }

    // In a tall row each part of the line keeps its closed place, this far from the top; rounded as the
    // closed layout snaps to whole pixels
    function closedTop(height: real): real {
        return Math.round((closedHeight - height) / 2);
    }

    Layout.fillWidth: true
    implicitWidth: line.implicitWidth + 2 * Theme.rowPadding
    // Tall: the line and Theme.rowInset under it (folded actions still count)
    implicitHeight: tall ? line.implicitHeight + Theme.rowInset : closedHeight
    radius: Theme.rowRadius
    color: "transparent"
    opacity: enabled ? 1 : Theme.disabledOpacity

    SelectionFill {
        radius: root.radius
        selected: root.selected
        hovered: root.hoverShown
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Theme.accentSoft
        visible: root.flashing
    }

    Timer {
        id: flashTimer

        interval: Theme.flashDuration
        onTriggered: {
            root.flashing = false;
            root.flashed();
        }
    }

    HoverHandler {
        id: hover
    }

    TapHandler {
        enabled: root.clickable
        onTapped: root.clicked()
    }

    TapHandler {
        acceptedButtons: Qt.RightButton | Qt.MiddleButton
        onTapped: (point, button) => root.secondaryClicked(button)
    }

    // One line of the title's font: where a wrapped title's first line stands
    Label {
        id: oneLine

        visible: false
        text: "X"
        mono: root.mono
    }

    RowLayout {
        id: line

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: root.tall ? parent.top : undefined
        anchors.verticalCenter: root.tall ? undefined : parent.verticalCenter
        anchors.leftMargin: Theme.rowPadding
        anchors.rightMargin: Theme.rowPadding
        spacing: Theme.rowPadding

        Item {
            id: leadBox

            Layout.alignment: root.tall ? Qt.AlignTop : 0
            Layout.topMargin: root.tall ? root.closedTop(implicitHeight) : 0
            visible: root.action || leadItems.childrenRect.width > 0
            implicitWidth: Math.max(Theme.rowIconSize, leadItems.width)
            implicitHeight: Math.max(Theme.rowIconSize, leadItems.height)

            // The view's lead, centred in the box
            Item {
                id: leadItems

                anchors.centerIn: parent
                width: childrenRect.width
                height: childrenRect.height
            }

            Icon {
                anchors.centerIn: parent
                visible: root.action
                width: Theme.iconMedium
                height: Theme.iconMedium
                name: "plus"
                color: Theme.inkDim
            }
        }

        ColumnLayout {
            id: texts

            Layout.fillWidth: true
            Layout.alignment: root.tall ? Qt.AlignTop : 0
            Layout.topMargin: root.tall ? root.closedTop(root.closedTextsHeight) : 0
            spacing: Theme.gapTight

            // (No title: the line takes no height, the subtitle comes first)
            RowLayout {
                id: titleRow

                Layout.fillWidth: true
                spacing: Theme.gap

                Rectangle {
                    // On the first line of a wrapped title
                    Layout.alignment: root.titleWraps ? Qt.AlignTop : 0
                    Layout.topMargin: root.titleWraps ? (oneLine.implicitHeight - height) / 2 : 0
                    visible: root.mark
                    implicitWidth: Theme.markSize
                    implicitHeight: Theme.markSize
                    radius: width / 2
                    color: Theme.accentInk
                }

                Label {
                    id: titleLabel

                    // As wide as the text, so the tag sits right after it. Whole pixels: the layout rounds
                    // a fractional width down and the text would elide.
                    Layout.fillWidth: true
                    Layout.maximumWidth: Math.ceil(implicitWidth)
                    visible: root.title !== ""
                    text: root.titleMatches.length > 0 ? root.marked(root.title, root.titleMatches) : root.title
                    textFormat: root.titleMatches.length > 0 ? Text.StyledText : Text.PlainText
                    mono: root.mono
                    color: root.muted ? Theme.inkMuted : Theme.ink
                    elide: root.expanded ? Text.ElideRight : root.titleElide
                    wrapMode: root.expanded ? Text.Wrap : Text.NoWrap
                    // Wrapped lines further apart (the extra goes under each line, so the first stays put)
                    lineHeight: root.titleWraps ? Theme.wrapLineHeight : 1

                    Binding on maximumLineCount {
                        when: root.expanded
                        value: Theme.rowExpandedLines
                    }
                }

                RowLayout {
                    id: tagRow

                    // Only as wide as its items (a nested layout fills by default)
                    Layout.fillWidth: false
                    Layout.alignment: root.titleWraps ? Qt.AlignTop : 0
                    Layout.topMargin: root.titleWraps ? (oneLine.implicitHeight - implicitHeight) / 2 : 0
                    spacing: Theme.gap
                }

                // Takes the spare room: without an item that can grow, a layout spreads it around
                Item {
                    Layout.fillWidth: true
                }
            }

            Label {
                id: subtitleLabel

                Layout.fillWidth: true
                visible: root.subtitle !== ""
                text: root.subtitleMatches.length > 0 ? root.marked(root.subtitle, root.subtitleMatches) : root.subtitle
                textFormat: root.subtitleMatches.length > 0 ? Text.StyledText : Text.PlainText
                color: mediaBox.visible ? Theme.inkDim : root.subtitleColor
                mono: root.subtitleMono
                font.pixelSize: root.subtitleMono ? Theme.tinyFontSize : Theme.smallFontSize
            }

            // The layout sizes it (narrower when the text's room is) and the item follows
            Loader {
                id: mediaBox

                Layout.topMargin: Theme.gap - texts.spacing
                active: root.expanded && root.media !== null
                visible: active
                sourceComponent: root.media
            }
        }

        Label {
            id: detailLabel

            Layout.preferredWidth: root.detailWidth
            Layout.maximumWidth: root.detailWidth
            Layout.alignment: root.tall ? Qt.AlignTop : 0
            Layout.topMargin: root.tall ? root.closedTop(implicitHeight) : 0
            visible: root.detail !== ""
            horizontalAlignment: Text.AlignRight
            text: root.detailMatches.length > 0 ? root.marked(root.detail, root.detailMatches) : root.detail
            textFormat: root.detailMatches.length > 0 ? Text.StyledText : Text.PlainText
            color: Theme.inkMuted
            font.pixelSize: Theme.smallFontSize
        }

        // The right end: the trailing items, or the actions in their place
        RowLayout {
            id: ends

            // Only as wide as its items (a nested layout fills by default)
            Layout.fillWidth: false
            Layout.alignment: root.tall ? Qt.AlignTop : 0
            Layout.topMargin: root.tall ? root.closedTop(implicitHeight) : 0
            spacing: 0

            RowLayout {
                id: trailingRow

                Layout.fillWidth: false
                visible: !root.showActions
                spacing: Theme.rowPadding
            }

            // Folded to no width rather than invisible: an invisible layout doesn't follow its items, so
            // an action that turned visible meanwhile would never count
            RowLayout {
                id: actionsRow

                Layout.fillWidth: false
                Layout.preferredWidth: root.showActions ? implicitWidth : 0
                Layout.maximumWidth: root.showActions ? implicitWidth : 0
                opacity: root.showActions ? (root.muted ? Theme.disabledOpacity : 1) : 0
                enabled: root.showActions
                spacing: Theme.gap
            }
        }
    }
}

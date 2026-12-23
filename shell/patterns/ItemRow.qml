pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.controls
import qs.lib
import qs.theme
import qs.widgets

// A row in a panel list: `lead`, `title`, `subtitle` (two lines), `tag`, muted `detail`, `trailing` values and
// `actions` (in the trailing place while hovered or `selected`). The lead: a `glyph` in `glyphColor` (over
// `glyphBase` in dotIdle: a meter's unlit part), a `picture` filling the lead box or a status `dot`; `lead`
// items for anything else; `leadShown` false keeps its room. Short of room the detail shrinks to
// Theme.rowDetailShare, then the title elides. *Matches: [start, end) ranges lit in accentInk. `expanded`: the
// title wraps and `media` shows under it. Hover lights it only when `clickable` or with actions. `action`: a
// list's closing "+ ..." row. Named ItemRow: a `Row` in qs.patterns would shadow QtQuick's.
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
    property string glyph: ""
    property string glyphBase: ""
    property color glyphColor: Theme.inkDim
    property string picture: ""
    property color dot: "transparent"
    property bool leadShown: true
    property Component media: null
    property alias tag: tagRow.data
    property alias trailing: trailingRow.data
    property alias actions: actionsRow.data

    readonly property bool hovered: hover.hovered
    // Some action shows (RowLayout skips hidden items)
    readonly property bool hasActions: actionsRow.implicitWidth > 0
    readonly property bool showActions: hasActions && (hover.hovered || actionsOnSelect && selected)
    // Selection follows the pointer (HoverSelect): the selection is the only highlight
    property bool hoverSelects: false
    readonly property bool hoverShown: hover.hovered && !hoverSelects && (clickable || hasActions)
    // By widths: lineCount depends on the line height it sets
    readonly property bool titleWraps: expanded && Math.ceil(titleLabel.implicitWidth) > titleLabel.width
    // The row grows under its first line; one that still fits a line keeps its height
    readonly property bool tall: titleWraps || mediaBox.active
    readonly property color ink: muted ? Theme.inkMuted : Theme.accentInk
    property bool flashing: false

    // The rows' kind of the list it is in (the nearest ListBox or ScrollBox; only a growable ScrollBox is a list)
    readonly property int listLines: {
        for (let p = parent; p !== null; p = p.parent) {
            const box = p as ListBox;
            if (box !== null)
                return box.lines;
            const scroll = p as ScrollBox;
            if (scroll !== null)
                return scroll.grows ? scroll.lines : 1;
        }
        return 1;
    }
    // Closed height: one or two lines (two in a list of two-line rows), or the lead with Theme.rowInset above
    // and below
    readonly property real closedHeight: Math.max(subtitle !== "" || listLines > 1 ? Theme.rowHeightTall : Theme.rowHeight, leadBox.implicitHeight + 2 * Theme.rowInset)
    readonly property real closedTextsHeight: Math.max(title !== "" ? oneLine.implicitHeight : 0, tagRow.implicitHeight, mark ? Theme.markSize : 0) + (subtitle !== "" ? texts.spacing + subtitleLabel.implicitHeight : 0)

    // Text width while the title fits, else down to Theme.rowDetailShare; implicit widths only (no loop)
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

    // In a tall row each part of the line keeps its closed place; rounded as the closed layout snaps to pixels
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
            visible: root.action || root.glyph !== "" || root.picture !== "" || root.dot.a > 0 || leadItems.childrenRect.width > 0
            opacity: root.leadShown ? 1 : 0
            implicitWidth: Math.max(Theme.rowIconSize, leadItems.width)
            implicitHeight: Math.max(Theme.rowIconSize, leadItems.height)

            Item {
                id: leadItems

                anchors.centerIn: parent
                width: childrenRect.width
                height: childrenRect.height
            }

            Icon {
                anchors.centerIn: parent
                visible: root.glyphBase !== ""
                width: Theme.iconMedium
                height: Theme.iconMedium
                name: root.glyphBase
                color: Theme.dotIdle
            }

            Icon {
                objectName: "glyph"
                anchors.centerIn: parent
                visible: root.action || root.glyph !== ""
                width: Theme.iconMedium
                height: Theme.iconMedium
                name: root.action ? "plus" : root.glyph
                color: root.action ? Theme.inkDim : root.glyphColor
            }

            IconImage {
                anchors.centerIn: parent
                visible: root.picture !== ""
                implicitSize: Theme.rowIconSize
                source: root.picture
                asynchronous: true
            }

            StatusDot {
                anchors.centerIn: parent
                visible: root.dot.a > 0
                implicitWidth: Theme.statusDotSmall
                implicitHeight: Theme.statusDotSmall
                color: root.dot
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

                    // As wide as the text, so the tag follows it. Whole pixels: the layout rounds a fractional
                    // width down and the text would elide.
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

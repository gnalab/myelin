pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

import qs.ui.controls
import qs.lib
import qs.theme
import qs.ui.widgets

import "../../lib/Ancestor.js" as Ancestor

// A row in a panel list: `lead`, `title`, `subtitle` (two lines), `tag`, muted `detail`, `trailing` values and
// `actions` (in the trailing place while hovered or `selected`), a `chevron` last; a field or a level in the
// trailing place is Theme.rowDetailShare of the row wide, a text that elides at most that. The lead: a `glyph`
// in `glyphColor` (over `glyphBase` in dotIdle: a meter's unlit part), a `picture` filling the lead box or a
// status `dot`; `lead` items for anything else.
// Short of room the detail shrinks to Theme.rowDetailShare, then the title elides. *Matches: [start, end)
// ranges lit in accentInk. `expanded`: the title wraps and `media` shows under it. `titleTone`: a Label tone for
// the title. `tagGlyph`: a glyph first among the tags, at the secondary text's size (a secured network's lock).
// `titleTabular`, `subtitleTabular`: that line's digits tabular.
// `subtitleStyled`: the subtitle is StyledText (links in accentInk; a click on a link emits `linkActivated`, the
// row doesn't take it); `subtitleLines` n: it wraps, at most n lines (0: one line as given). `progress` 0..1: a
// track under the texts (none below 0). `actionLine`: a line of controls (a FoldRow) groupGap under the texts, a
// control high. `end`: one item made elsewhere (a peek's content) that the row places in its end slot; with
// `endWraps` on a line of its own where the action line stands (`endBelow`) when beside the texts the title
// would keep fewer than its first three words. Hover lights it only when `clickable` or with actions. `action`: a list's
// closing "+ ..." row. `lines`: one or two, its list's kind (a row outside any list declares it); a subtitle in a
// one-line row shows in the end slot, with a warning. Every part of the line keeps the place it has in the closed
// row, whatever the row's height. Named ItemRow: a `Row` in qs.ui.patterns would shadow QtQuick's.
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
    property string titleTone: ""
    property string tagGlyph: ""
    property bool titleTabular: false
    property bool subtitleTabular: false
    property Item end: null
    property bool endWraps: false
    property bool subtitleStyled: false
    property int subtitleLines: 0
    property real progress: -1
    property Component actionLine: null
    property bool selected: false
    property bool actionsOnSelect: true
    property bool expanded: false
    property bool clickable: true
    property bool action: false
    property bool muted: false
    property bool mono: false
    property bool subtitleMono: false
    property alias lead: leadItems.data
    property string glyph: ""
    property string glyphBase: ""
    property color glyphColor: Theme.inkDim
    property string picture: ""
    property color dot: "transparent"
    property Component media: null
    property alias tag: tagRow.data
    property alias trailing: trailingRow.data
    property alias actions: actionsRow.data
    // "right": the row opens a page or a fold, "down": its fold is open; a chevron at the very end
    property string chevron: ""
    // Set by the Box it heads, never by a view: no hover or selection fill of its own (the box's fill marks
    // it); it stays clickable
    property bool boxHead: false
    // Its controls (end slot, actions, lead, tag) take the row size (Place.js)
    readonly property string place: "row"

    readonly property bool hovered: hover.hovered
    // Some action shows (RowLayout skips hidden items)
    readonly property bool hasActions: actionsRow.implicitWidth > 0
    readonly property bool showActions: hasActions && (hover.hovered || actionsOnSelect && selected)
    // Selection follows the pointer (HoverSelect): the selection is the only highlight
    property bool hoverSelects: false
    readonly property bool hoverShown: hover.hovered && !hoverSelects && !boxHead && (clickable || hasActions)
    // By widths (lineCount depends on the line height): wrapping only then, a title that fits one line keeps
    // the line box
    readonly property bool titleWraps: expanded && Math.ceil(titleLabel.implicitWidth) > titleLabel.width
    // The subtitle on more than one line (its line box is fixed: no lineCount loop)
    readonly property bool subtitleWrapped: subtitleLabel.visible && subtitleLabel.implicitHeight > subtitleLabel.lineStep + 0.5
    // The row grows under its first line; one that still fits a line keeps its height
    readonly property bool tall: titleWraps || subtitleWrapped || mediaBox.active || track.visible || actionLineBox.active || endBelow
    readonly property color ink: muted ? Theme.inkMuted : Theme.accentInk
    property bool flashing: false

    // The rows' kind of the list it is in (the nearest ListBox)
    readonly property int listLines: {
        const box = Ancestor.nearest(root, p => (p as ListBox) !== null) as ListBox;
        return box !== null ? box.lines : 1;
    }
    // One or two lines: its list's; a row outside any list declares it
    property int lines: listLines
    // A subtitle where the row has one line: shown in the end slot
    readonly property bool subtitleAtEnd: lines < 2 && subtitle !== ""
    // Closed height: one or two lines, or the lead with Theme.rowInset above and below. Its texts as two lines
    // in a two-line row with no subtitle too, so a subtitle coming or going moves nothing else.
    readonly property real closedHeight: Math.max(lines > 1 ? Theme.rowHeightTall : Theme.rowHeight, leadBox.implicitHeight + 2 * Theme.rowInset)
    readonly property real closedTextsHeight: Math.max(title !== "" ? oneLine.implicitHeight : 0, tagRow.implicitHeight) + (lines > 1 ? texts.spacing + subtitleLabel.lineStep : 0)

    // The end item under the texts: beside them the title would keep fewer than its first three words (its
    // implicit width counts, wherever it stands: no loop)
    readonly property bool endBelow: end !== null && endWraps && Math.ceil(end.implicitWidth) > 0 && width - 2 * Theme.rowPadding - (leadBox.visible ? leadBox.implicitWidth + line.spacing : 0) - line.spacing - Math.ceil(end.implicitWidth) < Math.ceil(threeWords.advanceWidth)

    // Text width while the title fits, else down to Theme.rowDetailShare; implicit widths only (no loop)
    readonly property int detailWidth: {
        if (detail === "")
            return 0;
        const natural = Math.ceil(detailLabel.implicitWidth);
        const others = (leadBox.visible ? leadBox.implicitWidth + line.spacing : 0) + ends.implicitWidth + line.spacing;
        const titleNeeds = Math.ceil(titleLabel.implicitWidth) + (tagRow.implicitWidth > 0 ? Theme.lineGap + tagRow.implicitWidth : 0);
        const room = width - 2 * Theme.rowPadding - others - line.spacing;
        return Math.min(natural, Math.max(Math.min(natural, Math.floor(Theme.rowDetailShare * width)), room - titleNeeds));
    }

    signal clicked
    signal secondaryClicked(int button)
    signal linkActivated(string link)
    signal flashed

    function warnSubtitleAtEnd(): void {
        if (subtitleAtEnd)
            Log.warnOnce("rows", "subtitle", "a row with a subtitle in a one-line list: the subtitle shows in its end slot");
    }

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

    // The end slot sizes what has no width of its own: a field or a level (also as a Loader's item) takes the
    // end share, Theme.rowDetailShare of the row; a text that elides is at most the end share wide
    readonly property int endShare: Math.round(width * Theme.rowDetailShare)

    function endWidth(end: Item): real {
        const shown = (end as Loader)?.item ?? end;
        return (shown as Field) !== null || (shown as LevelRow) !== null ? endShare : -1;
    }

    function placeEnds(): void {
        for (const c of trailingRow.children) {
            const end = c;
            if ((end as Loader) !== null || endWidth(end) >= 0)
                end.Layout.preferredWidth = Qt.binding(() => root.endWidth(end));
            else if ((end as Label) !== null && !(end as Label).whole)
                end.Layout.maximumWidth = Qt.binding(() => root.endShare);
        }
    }

    // A part's place in the closed row (in a tall row too), on a whole pixel
    function closedTop(height: real): real {
        return Math.round((closedHeight - height) / 2);
    }

    Layout.fillWidth: true
    implicitWidth: line.implicitWidth + 2 * Theme.rowPadding
    // Tall: the line and Theme.rowInset under it (folded actions still count)
    implicitHeight: tall ? line.implicitHeight + Theme.rowInset : closedHeight
    radius: fill.radius
    color: "transparent"
    opacity: enabled ? 1 : Theme.disabledOpacity

    // The list's kind is known once the row is in place
    onSubtitleAtEndChanged: Qt.callLater(warnSubtitleAtEnd)
    Component.onCompleted: Qt.callLater(warnSubtitleAtEnd)

    SelectionFill {
        id: fill

        selected: root.selected && !root.boxHead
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

    TextMetrics {
        id: threeWords

        font: Theme.roleFont(root.mono ? "code" : "body", root.titleTabular)
        text: root.endWraps ? root.title.trim().split(/\s+/).slice(0, 3).join(" ") : ""
    }

    // The end slot holds `end`, or the end line under the texts while endBelow
    Binding {
        target: root.end
        property: "parent"
        value: root.endBelow ? endLine : trailingRow
        when: root.end !== null
    }

    // One line of the title's font: where a wrapped title's first line stands
    Label {
        id: oneLine

        visible: false
        text: "X"
        role: root.mono ? "code" : "body"
    }

    RowLayout {
        id: line

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: Theme.rowPadding
        anchors.rightMargin: Theme.rowPadding
        spacing: Theme.rowPadding

        Item {
            id: leadBox

            Layout.alignment: Qt.AlignTop
            Layout.topMargin: root.closedTop(implicitHeight)
            visible: root.action || root.glyph !== "" || root.picture !== "" || root.dot.a > 0 || leadItems.childrenRect.width > 0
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
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: root.closedTop(root.closedTextsHeight)
            spacing: Theme.rowGap

            // (No title: the line takes no height, the subtitle comes first)
            RowLayout {
                id: titleRow

                Layout.fillWidth: true
                spacing: Theme.lineGap

                Label {
                    id: titleLabel

                    // As wide as the text, so the tag follows it. Whole pixels: the layout rounds a fractional
                    // width down and the text would elide.
                    Layout.fillWidth: true
                    Layout.maximumWidth: Math.ceil(implicitWidth)
                    visible: root.title !== ""
                    text: root.titleMatches.length > 0 ? root.marked(root.title, root.titleMatches) : root.title
                    textFormat: root.titleMatches.length > 0 ? Text.StyledText : Text.PlainText
                    role: root.mono ? "code" : "body"
                    tone: root.muted ? "muted" : root.titleTone
                    tabular: root.titleTabular
                    elide: root.expanded ? Text.ElideRight : root.titleElide
                    // Wrapped lines wrapBox apart: the extra goes under each line, so the first stays put
                    wrapMode: root.titleWraps ? Text.Wrap : Text.NoWrap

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
                    spacing: Theme.lineGap

                    Icon {
                        visible: root.tagGlyph !== ""
                        implicitWidth: Theme.textRoles.secondary.size
                        implicitHeight: Theme.textRoles.secondary.size
                        name: root.tagGlyph
                        color: Theme.inkMuted
                    }
                }

                // Takes the spare room: without an item that can grow, a layout spreads it around
                Item {
                    Layout.fillWidth: true
                }
            }

            Label {
                id: subtitleLabel

                Layout.fillWidth: true
                visible: root.subtitle !== "" && !root.subtitleAtEnd
                text: root.subtitleMatches.length > 0 ? root.marked(root.subtitle, root.subtitleMatches) : root.subtitle
                textFormat: root.subtitleStyled || root.subtitleMatches.length > 0 ? Text.StyledText : Text.PlainText
                linkColor: Theme.accentInk
                role: root.subtitleMono ? "secondaryCode" : "secondary"
                color: mediaBox.visible ? Theme.inkDim : root.subtitleColor
                tabular: root.subtitleTabular
                wrapMode: root.subtitleLines > 0 ? Text.Wrap : Text.NoWrap
                onLinkActivated: link => root.linkActivated(link)

                Binding on maximumLineCount {
                    when: root.subtitleLines > 0
                    value: root.subtitleLines
                }
            }

            // The layout sizes it (narrower when the text's room is) and the item follows
            Loader {
                id: mediaBox

                Layout.topMargin: Theme.lineGap - texts.spacing
                active: root.expanded && root.media !== null
                visible: active
                sourceComponent: root.media
            }

            Track {
                id: track

                Layout.fillWidth: true
                Layout.topMargin: Theme.lineGap - texts.spacing
                visible: root.progress >= 0
                value: root.progress
            }

            // As high as a control: the line's own room would stand between it and the texts
            Loader {
                id: actionLineBox

                Layout.fillWidth: true
                Layout.preferredHeight: Theme.controlHeight
                Layout.topMargin: Theme.groupGap - texts.spacing
                active: root.actionLine !== null
                visible: active
                sourceComponent: root.actionLine
            }

            // Where the action line stands, for the end item while endBelow
            RowLayout {
                id: endLine

                Layout.fillWidth: true
                Layout.preferredHeight: Theme.controlHeight
                Layout.topMargin: Theme.groupGap - texts.spacing
                visible: root.endBelow
            }
        }

        Label {
            id: detailLabel

            Layout.preferredWidth: root.detailWidth
            Layout.maximumWidth: root.detailWidth
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: root.closedTop(implicitHeight)
            visible: root.detail !== ""
            horizontalAlignment: Text.AlignRight
            text: root.detailMatches.length > 0 ? root.marked(root.detail, root.detailMatches) : root.detail
            textFormat: root.detailMatches.length > 0 ? Text.StyledText : Text.PlainText
            role: "secondary"
            tone: "muted"
        }

        RowLayout {
            id: ends

            // Only as wide as its items (a nested layout fills by default)
            Layout.fillWidth: false
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: root.closedTop(implicitHeight)
            spacing: 0

            Label {
                Layout.rightMargin: trailingRow.visible && trailingRow.implicitWidth > 0 ? Theme.rowPadding : 0
                visible: root.subtitleAtEnd && !root.showActions
                text: root.subtitle
                textFormat: Text.PlainText
                role: "secondary"
                color: root.subtitleColor
            }

            RowLayout {
                id: trailingRow

                Layout.fillWidth: false
                visible: !root.showActions
                spacing: Theme.rowPadding

                onChildrenChanged: root.placeEnds()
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
                spacing: Theme.lineGap
            }

            Icon {
                objectName: "chevron"
                Layout.leftMargin: trailingRow.visible && trailingRow.implicitWidth > 0 || root.showActions ? Theme.rowPadding : 0
                visible: root.chevron !== ""
                implicitWidth: Theme.iconSmall
                implicitHeight: Theme.iconSmall
                name: root.chevron === "down" ? "chevron-down" : "chevron-right"
                color: Theme.inkMuted
            }
        }
    }
}

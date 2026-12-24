//@ pragma StateDir $BASE/myelin
// tests/widgets: each piece on its own; real pointer moves through QtTest's TestCase, never run as a
// test case itself.
import QtQuick
import QtQuick.Layouts
import QtTest
import Quickshell
import Quickshell.Widgets

import qs.ui.patterns
import qs.theme
import qs.ui.widgets
import qs.testlib

ShellRoot {
    id: root

    // The row HoverSelect picked last
    property int picked: -1
    // Where the open row's parts stood closed: { name: y }
    property var closed: ({})
    property int headClicks: 0
    property int richClicks: 0
    property string richLink: ""
    // Where the rich row's lead and title stood before it opened
    property var richClosed: ({})

    function eq(name: string, got: var, want: var): bool {
        return t.check(name, got, want);
    }
    function top(item: var, row: var): real {
        return item.mapToItem(row, 0, 0).y;
    }
    // The open row's parts whose place must not move
    function firstLine(): var {
        return {
            lead: t.find(openRow, "lead"),
            title: t.find(openRow, x => x instanceof Label && x.text === openRow.title),
            detail: t.find(openRow, x => x instanceof Label && x.text === "Detail"),
            button: t.find(openRow, "button")
        };
    }
    function fillOf(row: var): var {
        return t.piece(row, SelectionFill);
    }
    function point(item: var): void {
        tc.mouseMove(item, item.width / 2, item.height / 2);
    }
    // A row's line parts off their place in the closed row (centred in it, on a whole pixel): [y, want] each
    function misplaced(row: var): var {
        const line = t.find(row, x => x instanceof RowLayout && x.parent === row);
        if (line === null)
            return ["no line"];
        return Array.from(line.children).filter(c => c.visible && c.width > 0).map(c => [root.top(c, row), Math.round((row.closedHeight - (c instanceof ColumnLayout ? row.closedTextsHeight : c.height)) / 2)]).filter(p => p[0] !== p[1]);
    }

    FloatingWindow {
        id: win

        implicitWidth: 800
        implicitHeight: 2000
        visible: true
        color: "black"

        Column {
            x: 20
            width: 500
            spacing: 10

            // A value and a name in a line too short for both; both fill (a layout keeps an item that
            // doesn't at its implicit width), so the layout shrinks both to their minimums
            RowLayout {
                width: 120
                spacing: 0

                Label {
                    id: nameLabel

                    Layout.fillWidth: true
                    text: "A rather long name of something"
                }

                Label {
                    id: valueLabel

                    Layout.fillWidth: true
                    fit: "value"
                    text: "100 % of something long"
                }
            }

            ItemRow {
                id: plainRow

                width: 500
                clickable: false
                title: "Read-only"
            }

            ItemRow {
                id: clickRow

                width: 500
                title: "Clickable"
            }

            ItemRow {
                id: actionRow

                width: 500
                clickable: false
                title: "With actions"

                actions: Rectangle {
                    objectName: "act"
                    implicitWidth: 22
                    implicitHeight: 22
                    color: "red"
                }
            }

            // Outside any list: a row that says it has two lines, and a one-line row with a subtitle (shown
            // in its end slot)
            ItemRow {
                id: declaredRow

                width: 500
                lines: 2
                title: "Two lines"
            }

            ItemRow {
                id: endSubtitleRow

                width: 500
                title: "One line"
                subtitle: "State"

                trailing: Rectangle {
                    objectName: "endItem"
                    implicitWidth: 22
                    implicitHeight: 22
                    color: "red"
                }
            }

            // A box's head and a row in its body, both selected
            Box {
                id: headBox

                width: 500
                kind: "open"

                head: ItemRow {
                    id: boxHeadRow

                    selected: true
                    title: "Head"
                    onClicked: root.headClicks++
                }

                ItemRow {
                    id: boxBodyRow

                    selected: true
                    title: "Body"
                }
            }

            ItemRow {
                id: openRow

                width: 500
                selected: true
                title: "A title long enough to wrap onto a second line once the row is open, and then some more words"
                detail: "Detail"

                lead: Rectangle {
                    objectName: "lead"
                    implicitWidth: 20
                    implicitHeight: 20
                    color: "blue"
                }

                actions: Rectangle {
                    objectName: "button"
                    implicitWidth: 22
                    implicitHeight: 22
                    color: "red"
                }

                media: Component {
                    Rectangle {
                        objectName: "media"
                        implicitWidth: 80
                        implicitHeight: 40
                        color: "green"
                    }
                }
            }

            // A notification's kind of row: a title in a tone, a styled subtitle with a link that wraps once the
            // row lets it, then a track and an actions line under the texts
            ItemRow {
                id: richRow

                width: 500
                lines: 2
                title: "Critical"
                titleTone: "bad"
                subtitle: '<a href="https://example.org/">a link</a> and words enough to wrap onto a second line once the row lets its subtitle wrap, and then some more words'
                subtitleStyled: true
                subtitleLines: 1
                onClicked: root.richClicks++
                onLinkActivated: link => root.richLink = link

                lead: Rectangle {
                    objectName: "richLead"
                    implicitWidth: 20
                    implicitHeight: 20
                    color: "blue"
                }
            }

            // A tag glyph after the title, and a row without one
            ItemRow {
                id: glyphTagRow

                width: 500
                title: "Secured"
                tagGlyph: "lock"
            }

            // Pictures sized by their kind
            Picture {
                id: smallPicture

                kind: "small"
            }

            Picture {
                id: largePicture

                aspect: 1.5
            }

            Component {
                id: richLine

                Rectangle {
                    objectName: "richLine"
                    color: "green"
                }
            }

            ColumnLayout {
                width: 500
                spacing: 0

                // Lines with no filling item: ButtonLine keeps its items at the start, FormActions at the end
                ButtonLine {
                    id: bareButtons

                    Rectangle {
                        implicitWidth: 20
                        implicitHeight: 10
                    }

                    Rectangle {
                        implicitWidth: 20
                        implicitHeight: 10
                    }
                }

                FormActions {
                    id: bareActions

                    Rectangle {
                        implicitWidth: 20
                        implicitHeight: 10
                    }

                    Rectangle {
                        implicitWidth: 20
                        implicitHeight: 10
                    }
                }

                Section {
                    id: bareSection

                    title: "Bare"
                }

                Section {
                    id: fullSection

                    title: "With content"

                    Rectangle {
                        id: sectionContent

                        Layout.fillWidth: true
                        implicitHeight: 10
                        color: "gray"
                    }

                    Rectangle {
                        id: sectionContent2

                        Layout.fillWidth: true
                        implicitHeight: 10
                        color: "gray"
                    }
                }

                // Rows rowGap apart, a part (a ButtonLine, a Section) groupGap from its neighbours; a hidden part
                // takes nothing
                Section {
                    id: partsSection

                    Rectangle {
                        id: partsRowA

                        Layout.fillWidth: true
                        implicitHeight: 10
                        color: "gray"
                    }

                    ButtonLine {
                        visible: false

                        Rectangle {
                            implicitWidth: 20
                            implicitHeight: 10
                        }
                    }

                    Rectangle {
                        id: partsRowB

                        Layout.fillWidth: true
                        implicitHeight: 10
                        color: "gray"
                    }

                    ButtonLine {
                        id: partsLine

                        Rectangle {
                            implicitWidth: 20
                            implicitHeight: 10
                        }
                    }

                    Rectangle {
                        id: partsRowC

                        Layout.fillWidth: true
                        implicitHeight: 10
                        color: "gray"
                    }

                    Section {
                        id: partsSub

                        title: "Sub"
                    }
                }

                Section {
                    id: plainSection

                    Rectangle {
                        id: plainContent

                        Layout.fillWidth: true
                        implicitHeight: 10
                        color: "gray"
                    }

                    // An untitled Section is rows: rowGap from its neighbours
                    Section {
                        id: plainSub

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 10
                        }
                    }
                }
            }

            // A section in a hidden panel: its gaps by what it shows of its own, a part's too
            Item {
                visible: false

                Section {
                    id: hiddenSection

                    width: 500

                    Rectangle {
                        visible: false
                        implicitHeight: 10
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 10
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 10
                    }
                }
            }

            ColumnLayout {
                id: emptyBox

                width: 400
                height: 300
                spacing: 0

                EmptyState {
                    id: empty

                    text: "Nothing here"
                    reason: "Why not"
                }
            }

            // An EmptyState: two of the list's rows it stands for and the row gap, another item's height; for
            // nothing two one-line rows
            ColumnLayout {
                width: 400
                spacing: 0

                EmptyState {
                    id: emptyOfList

                    standsFor: hiddenList
                    text: "No rows"
                }

                ListBox {
                    id: hiddenList

                    visible: false
                    lines: 2
                }

                EmptyState {
                    id: emptyAlone

                    text: "No rows"
                }

                EmptyState {
                    id: emptyOfItem

                    standsFor: hiddenItem
                    text: "No rows"
                }

                Item {
                    id: hiddenItem

                    visible: false
                    implicitHeight: 123
                }
            }

            // Leads: a glyph at 14 in the 20 lead box, a picture filling it, a status dot
            RowLayout {
                width: 500

                ItemRow {
                    id: glyphRow

                    title: "Glyph"
                    glyph: "wifi"
                }

                ItemRow {
                    id: pictureRow

                    title: "Picture"
                    picture: Qt.resolvedUrl("icons/wifi.svg")
                }

                ItemRow {
                    id: dotRow

                    title: "Dot"
                    dot: Theme.good
                }
            }

            // A row takes its list's kind: two lines in a ListBox of two-line rows, one in a ScrollBox (no list)
            RowLayout {
                width: 500

                // A row needs room for its padding to lay out
                ListBox {
                    id: tallList

                    Layout.preferredWidth: 200
                    lines: 2
                    values: ["a"]

                    delegate: ItemRow {
                        required property string modelData

                        width: ListView.view.width
                        title: modelData
                    }
                }

                ScrollBox {
                    ItemRow {
                        id: bodyRow

                        title: "c"
                    }
                }
            }

            ListView {
                id: hsList

                width: 500
                height: 3 * Theme.rowHeight
                model: 3

                delegate: ItemRow {
                    required property int index

                    width: 500
                    title: "Row " + index
                }

                HoverSelect {
                    listView: hsList
                    onPicked: index => root.picked = index
                }
            }
        }

        // One line of each role, wrapped text, and the fonts' own lines at the four role sizes
        Column {
            x: 560
            width: 200

            Repeater {
                id: roleLines

                model: Object.keys(Theme.textRoles)

                Label {
                    required property string modelData

                    role: modelData
                    text: "Xg " + modelData
                }
            }

            Label {
                id: wrapped

                width: 120
                wrapMode: Text.Wrap
                text: "words enough to wrap onto three lines at least"
            }

            Label {
                id: wrappedSecondary

                width: 120
                role: "secondary"
                wrapMode: Text.Wrap
                text: "words enough to wrap onto three lines at least"
            }

            Repeater {
                id: fontLines

                model: [[1, Theme.font], [1, Theme.monoFont], [0, Theme.font], [0, Theme.monoFont], [-1, Theme.font], [-1, Theme.monoFont], [-2, Theme.font], [-2, Theme.monoFont]]

                Item {
                    id: fontLine

                    required property var modelData
                    readonly property real lineHeight: metrics.height

                    FontMetrics {
                        id: metrics

                        font.family: fontLine.modelData[1]
                        font.pixelSize: Theme.px(Theme.unit + fontLine.modelData[0])
                    }
                }
            }
        }

        TestCase {
            id: tc

            name: "widgets"
            when: false
        }
    }

    Runner {
        id: t

        prefix: "pieces: "
        steps: [() => t.waitFor(() => openRow.width > 0 && root.firstLine().title !== null && hsList.itemAtIndex(2) !== null, 5000, "the pieces laid out"), () => {
                eq("label: value does not elide", valueLabel.elide, Text.ElideNone);
                t.ok("label: value has its whole width", valueLabel.width >= Math.ceil(valueLabel.implicitWidth), `${valueLabel.width} < ${valueLabel.implicitWidth}`);
                eq("label: value not truncated", valueLabel.truncated, false);
                t.ok("label: the name beside it gave way", nameLabel.width < nameLabel.implicitWidth, `${nameLabel.width} of ${nameLabel.implicitWidth}`);
                eq("label: a name elides at its end", nameLabel.elide, Text.ElideRight);
                eq("picture: small a thumbnail, large previewHeight high and `aspect` times as wide", [smallPicture.width, smallPicture.height, largePicture.width, largePicture.height], [Theme.thumbWidth, Theme.thumbHeight, Math.round(1.5 * Theme.previewHeight), Theme.previewHeight]);
                const tagIcons = r => t.findAll(r, x => x instanceof Icon && x.visible && x.name === "lock");
                eq("rows: a tag glyph at the secondary text's size after the title, none without", [tagIcons(glyphTagRow).map(i => [i.width, i.height, Math.round(i.mapToItem(glyphTagRow, 0, 0).x) > Math.round(t.find(glyphTagRow, x => x instanceof Label && x.text === "Secured").mapToItem(glyphTagRow, 0, 0).x)]), t.findAll(clickRow, x => x instanceof Icon && x.visible).length], [[[Theme.textRoles.secondary.size, Theme.textRoles.secondary.size, true]], 0]);

                // Roles: sizes from the scale, each one line its lineBox tall; the box holds the ui and the mono
                // font's line at the size of the role it stands in for
                const roles = Theme.textRoles;
                const lineOf = r => roleLines.itemAt(Object.keys(roles).indexOf(r));
                const size = k => Theme.px(Theme.unit + k);
                eq("roles: sizes", ["title", "body", "strong", "code", "secondary", "control", "secondaryCode", "caption"].map(r => roles[r].size), [size(1), size(0), size(0), size(0), size(-1), size(-1), size(-2), size(-2)]);
                eq("roles: a Label at its role's size", Object.keys(roles).map(r => lineOf(r)?.font.pixelSize), Object.keys(roles).map(r => roles[r].size));
                eq("roles: code in the mono font, the rest in the ui font", Object.keys(roles).map(r => lineOf(r)?.font.family === Theme.monoFont), Object.keys(roles).map(r => r === "code" || r === "secondaryCode"));
                eq("roles: one line is its lineBox tall", Object.keys(roles).map(r => lineOf(r)?.height), Object.keys(roles).map(r => roles[r].lineBox));
                const box = k => {
                    const i = [1, 0, -1, -2].indexOf(k);
                    return Math.ceil(Math.max(fontLines.itemAt(2 * i).lineHeight, fontLines.itemAt(2 * i + 1).lineHeight));
                };
                eq("roles: the line box holds both fonts' lines", ["title", "body", "secondary", "caption"].map(r => roles[r].lineBox), [box(1), box(0), box(-1), box(-2)]);
                eq("roles: a code line as tall as the line it stands in for", [lineOf("code")?.height, lineOf("secondaryCode")?.height], [lineOf("body")?.height, lineOf("secondary")?.height]);
                eq("roles: wrapped lines wrapBox apart", [wrapped.lineCount >= 3, wrapped.height, wrappedSecondary.lineCount >= 3, wrappedSecondary.height], [true, wrapped.lineCount * roles.body.wrapBox, true, wrappedSecondary.lineCount * roles.secondary.wrapBox]);
                t.ok("roles: wrapped lines at least a line box apart", Object.keys(roles).every(r => roles[r].wrapBox >= roles[r].lineBox), JSON.stringify(roles));

                const kids = l => [...l.contentItem.children, ...(l.contentItem.children[0]?.children ?? [])].filter(c => c instanceof Rectangle);
                const xs = l => kids(l).map(c => Math.round(c.mapToItem(l, 0, 0).x));
                eq("button line: items together at the start", xs(bareButtons), [bareButtons.leftPadding, bareButtons.leftPadding + 20 + bareButtons.spacing]);
                eq("form actions: buttons together at the end", xs(bareActions), [Math.round(bareActions.width) - Theme.rowPadding - 40 - Theme.lineGap, Math.round(bareActions.width) - Theme.rowPadding - 20]);
                eq("section: header height", bareSection.header.height, Theme.headerHeight);
                eq("section: no gap above", root.top(bareSection.header, bareSection), 0);
                eq("section: alone, header and gap below", bareSection.implicitHeight, Theme.headerHeight + Theme.rowGap);
                eq("section: content under the gap", root.top(sectionContent, fullSection), Theme.headerHeight + Theme.rowGap);
                eq("section: its rows rowGap apart", root.top(sectionContent2, fullSection) - root.top(sectionContent, fullSection) - sectionContent.height, Theme.rowGap);
                eq("section: no Divider of its own", t.piece(fullSection, Divider), null);
                const bottom = (item, sec) => root.top(item, sec) + Math.round(item.height);
                eq("section: rows rowGap apart, parts groupGap from their neighbours", [root.top(partsRowA, partsSection), root.top(partsRowB, partsSection) - bottom(partsRowA, partsSection), root.top(partsLine, partsSection) - bottom(partsRowB, partsSection), root.top(partsRowC, partsSection) - bottom(partsLine, partsSection), root.top(partsSub, partsSection) - bottom(partsRowC, partsSection)], [0, Theme.rowGap, Theme.groupGap, Theme.groupGap, Theme.groupGap]);
                eq("section: no title, no header", [plainSection.header.visible, root.top(plainContent, plainSection)], [false, 0]);
                eq("section: an untitled Section in it rowGap from a row", root.top(plainSub, plainSection) - bottom(plainContent, plainSection), Theme.rowGap);
                eq("section: rows rowGap apart in a hidden panel, a row hidden itself takes nothing", hiddenSection.implicitHeight, 2 * 10 + Theme.rowGap);

                eq("empty: fills the parent's height", empty.height, emptyBox.height);
                eq("empty: two of its list's rows tall", emptyOfList.implicitHeight, 2 * Theme.rowHeightTall + Theme.rowGap);
                eq("empty: standing for nothing, two one-line rows tall", emptyAlone.implicitHeight, Theme.emptyHeight);
                eq("empty: standing for an item, as tall", emptyOfItem.implicitHeight, 123);
                const leadOf = r => t.find(r, x => x instanceof Icon && x.visible || x instanceof IconImage && x.visible || x instanceof StatusDot && x.visible);
                eq("lead: a glyph, a picture, a dot", [glyphRow, pictureRow, dotRow].map(r => {
                    const l = leadOf(r);
                    return l ? [l.width, l.height] : null;
                }), [[Theme.iconMedium, Theme.iconMedium], [Theme.rowIconSize, Theme.rowIconSize], [Theme.statusDotSmall, Theme.statusDotSmall]]);
                eq("lead: the text column after the lead box", [glyphRow, pictureRow, dotRow].map(r => Math.round(t.find(r, x => x instanceof Label && x.text === r.title).mapToItem(r, 0, 0).x)), Array(3).fill(Theme.rowPadding + Theme.rowIconSize + Theme.rowPadding));
                eq("rows: two lines high in a ListBox of two-line rows, one elsewhere", [tallList.itemAtIndex(0)?.height, bodyRow.height], [Theme.rowHeightTall, Theme.rowHeight]);
                eq("rows: outside any list, the lines it declares", declaredRow.height, Theme.rowHeightTall);
                eq("rows: a subtitle doesn't add a line", endSubtitleRow.height, Theme.rowHeight);
                const endText = t.find(endSubtitleRow, x => x instanceof Label && x.text === "State" && x.visible);
                const endItem = t.find(endSubtitleRow, "endItem");
                eq("rows: a one-line row's subtitle in its end slot, as wide as its text, before the trailing item", endText && endItem ? [Math.round(endText.mapToItem(endSubtitleRow, 0, 0).x), Math.round(endText.mapToItem(endSubtitleRow, endText.width, 0).x), Math.round(endItem.mapToItem(endSubtitleRow, endItem.width, 0).x)] : null, [Math.round(endItem?.mapToItem(endSubtitleRow, 0, 0).x ?? 0) - Theme.rowPadding - Math.round(endText?.implicitWidth ?? 0), Math.round(endItem?.mapToItem(endSubtitleRow, 0, 0).x ?? 0) - Theme.rowPadding, endSubtitleRow.width - Theme.rowPadding]);
                eq("box: its head at its top edge, the body rowGap under it, rowInset under the body", [root.top(boxHeadRow, headBox), root.top(boxBodyRow, headBox), headBox.height], [0, boxHeadRow.height + Theme.rowGap, boxHeadRow.height + Theme.rowGap + boxBodyRow.height + Theme.rowInset]);
                eq("box: the head as wide as the box", boxHeadRow.width, headBox.width);
                eq("box: marks its head, not its rows", [boxHeadRow.boxHead, boxBodyRow.boxHead], [true, false]);
                eq("box: a selected head has no fill of its own", root.fillOf(boxHeadRow).selected, false);
                eq("box: a row inside takes the box's corners, one outside a row's", [root.fillOf(boxBodyRow).selected, root.fillOf(boxBodyRow).radius, root.fillOf(clickRow).radius], [true, headBox.radius, Theme.rowRadius]);
                const lines = t.findAll(empty, x => x instanceof Label && x.visible);
                eq("empty: two lines", lines.length, 2);
                const a = lines[0].mapToItem(emptyBox, 0, 0).y;
                const b = lines[1].mapToItem(emptyBox, 0, lines[1].height).y;
                t.ok("empty: lines centred in the parent", Math.abs((a + b) / 2 - emptyBox.height / 2) <= 1, `lines ${a}..${b}, parent ${emptyBox.height}`);
                for (const l of lines) {
                    const x = l.mapToItem(emptyBox, 0, 0).x + (l.width - l.contentWidth) / 2 + l.contentWidth / 2;
                    t.ok(`empty: "${l.text}" centred across`, Math.abs(x - emptyBox.width / 2) <= 1, `centre ${x}, parent ${emptyBox.width}`);
                }

                // The open row: where its first line's parts stand closed
                const f = root.firstLine();
                const c = {};
                for (const k of Object.keys(f)) {
                    t.ok(`open: ${k} found`, f[k] !== null, "");
                    c[k] = f[k] ? root.top(f[k], openRow) : NaN;
                }
                root.closed = c;
                eq("open: closed, one line high", openRow.height, Theme.rowHeight);
                openRow.expanded = true;
                return t.waitFor(() => t.find(openRow, "media")?.height > 0 && openRow.height > Theme.rowHeight, 3000, "the row opened");
            }, () => t.hold(100), () => {
                // Laid out (a list's row learns its kind once in place); the open row too
                eq("rows: every part on its closed place", [clickRow, actionRow, declaredRow, endSubtitleRow, openRow, glyphRow, tallList.itemAtIndex(0), hsList.itemAtIndex(0)].map(r => root.misplaced(r)), Array(8).fill([]));
                const f = root.firstLine();
                t.ok("open: the title wraps", openRow.titleWraps, "");
                eq("open: its lines wrapBox apart", f.title.height, f.title.lineCount * Theme.textRoles.body.wrapBox);
                for (const k of Object.keys(root.closed)) {
                    const y = root.top(f[k], openRow);
                    t.ok(`open: ${k} keeps its place`, y === root.closed[k], `closed ${root.closed[k]}, open ${y}`);
                }
                const media = t.find(openRow, "media");
                t.ok("open: the media under the title", root.top(media, openRow) >= root.top(f.title, openRow) + f.title.height, `media ${root.top(media, openRow)}, title ${root.top(f.title, openRow)}+${f.title.height}`);
                openRow.expanded = false;
                return t.waitFor(() => openRow.height === Theme.rowHeight, 3000, "the row closed");
            }, () => {
                // The rich row closed: two lines high, its subtitle one line of StyledText
                const title = t.find(richRow, x => x instanceof Label && x.text === richRow.title);
                const sub = t.find(richRow, x => x instanceof Label && x.text === richRow.subtitle && x.visible);
                eq("rich: the title in its tone", String(title?.color), String(Theme.bad));
                eq("rich: closed, two lines high", richRow.height, Theme.rowHeightTall);
                eq("rich: the subtitle StyledText on one line", [sub?.textFormat, sub?.height], [Text.StyledText, Theme.textRoles.secondary.wrapBox]);
                root.richClosed = {
                    lead: root.top(t.find(richRow, "richLead"), richRow),
                    title: root.top(title, richRow)
                };
                richRow.subtitleLines = 4;
                return t.waitFor(() => richRow.height > Theme.rowHeightTall, 3000, "the rich row's subtitle wrapped");
            }, () => t.hold(100), () => {
                const sub = t.find(richRow, x => x instanceof Label && x.text === richRow.subtitle && x.visible);
                eq("rich: a wrapped subtitle grows the row, rowInset under it", richRow.height, Math.round(sub.mapToItem(richRow, 0, sub.height).y) + Theme.rowInset);
                richRow.progress = 0.5;
                richRow.actionLine = richLine;
                return t.waitFor(() => t.find(richRow, "richLine")?.height > 0, 3000, "the rich row's actions line");
            }, () => t.hold(100), () => {
                const sub = t.find(richRow, x => x instanceof Label && x.text === richRow.subtitle && x.visible);
                const track = t.find(richRow, x => x instanceof Track && x.visible);
                const line = t.find(richRow, "richLine");
                const bottom = item => root.top(item, richRow) + Math.round(item.height);
                t.ok("rich: open, the subtitle wraps (at most its lines)", sub.height > Theme.textRoles.secondary.wrapBox && sub.lineCount <= 4, [sub.height, sub.lineCount]);
                eq("rich: the track lineGap under the subtitle, half filled", track ? [root.top(track, richRow) - bottom(sub), track.value] : null, [Theme.lineGap, 0.5]);
                eq("rich: the actions line groupGap under the texts, a control high", line ? [root.top(line, richRow) - bottom(track), line.height] : null, [Theme.groupGap, Theme.controlHeight]);
                eq("rich: the row ends rowInset under the actions line", richRow.height, bottom(line) + Theme.rowInset);
                eq("rich: the lead and the title keep their places", [root.top(t.find(richRow, "richLead"), richRow), root.top(t.find(richRow, x => x instanceof Label && x.text === richRow.title), richRow)], [root.richClosed.lead, root.richClosed.title]);
                tc.mouseClick(sub, 8, Theme.textRoles.secondary.lineBox / 2);
                eq("rich: a click on a link opens it, not the row", [root.richLink, root.richClicks], ["https://example.org/", 0]);
                const title = t.find(richRow, x => x instanceof Label && x.text === richRow.title);
                tc.mouseClick(title, 5, title.height / 2);
                eq("rich: a click elsewhere clicks the row", root.richClicks, 1);
            }, () => {
                root.point(plainRow);
                return t.waitFor(() => plainRow.hovered, 3000, "the pointer on the read-only row");
            }, () => {
                eq("hover: read-only row stays unlit", root.fillOf(plainRow).hovered, false);
                root.point(clickRow);
                return t.waitFor(() => clickRow.hovered, 3000, "the pointer on the clickable row");
            }, () => {
                eq("hover: a row with a click lights", root.fillOf(clickRow).hovered, true);
                root.point(actionRow);
                return t.waitFor(() => actionRow.hovered, 3000, "the pointer on the row with actions");
            }, () => {
                eq("hover: a row with actions lights", root.fillOf(actionRow).hovered, true);
                eq("hover: its actions show", actionRow.showActions, true);
                // A muted row dims its actions (they still work)
                const act = t.find(actionRow, "act");
                eq("muted: actions in full on a row not muted", act.parent.opacity, 1);
                actionRow.muted = true;
                eq("muted: a muted row dims its actions", act.parent.opacity, Theme.disabledOpacity);
                eq("muted: still enabled", act.parent.enabled, true);
                actionRow.muted = false;
                root.point(boxHeadRow);
                return t.waitFor(() => boxHeadRow.hovered, 3000, "the pointer on the box's head");
            }, () => {
                eq("box: its head doesn't light on hover", root.fillOf(boxHeadRow).hovered, false);
                tc.mouseClick(boxHeadRow, boxHeadRow.width / 2, boxHeadRow.height / 2);
                eq("box: its head stays clickable", root.headClicks, 1);
                tc.mouseClick(bareSection.header, 10, bareSection.header.height / 2);
                eq("section: a header that doesn't fold takes no click", bareSection.folded, false);
                bareSection.status = "Up 5d";
                bareSection.statusTone = "muted";
                const st = t.find(bareSection, x => x instanceof Label && x.text === "Up 5d");
                eq("section: the status in its tone (muted)", String(st?.color), String(Theme.inkMuted));
                bareSection.statusTone = "bad";
                eq("section: the status in its tone (bad)", String(st?.color), String(Theme.bad));
                bareSection.statusTone = "";
                bareSection.status = "";
                // HoverSelect leaves the rows their hover; a move selects
                const row = hsList.itemAtIndex(1);
                root.point(row);
                return t.waitFor(() => row.hovered, 3000, "the pointer on a HoverSelect list's row");
            }, () => {
                const row = hsList.itemAtIndex(1);
                eq("hoverselect: the row under the pointer lights", root.fillOf(row).hovered, true);
                tc.mouseMove(row, row.width / 2 + 4, row.height / 2);
                return t.waitFor(() => root.picked === 1, 3000, "HoverSelect picking the row");
            }, () => {
                eq("hoverselect: a move picks the row", root.picked, 1);
                tc.mouseMove(win.contentItem, 590, 1090);
            }]
    }
}

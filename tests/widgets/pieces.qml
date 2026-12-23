//@ pragma StateDir $BASE/myelin
// tests/widgets: each piece on its own; real pointer moves through QtTest's TestCase, never run as a
// test case itself.
import QtQuick
import QtQuick.Layouts
import QtTest
import Quickshell
import Quickshell.Widgets

import qs.patterns
import qs.theme
import qs.widgets
import qs.testlib

ShellRoot {
    id: root

    // The row HoverSelect picked last
    property int picked: -1
    // Where the open row's parts stood closed: { name: y }
    property var closed: ({})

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

    FloatingWindow {
        id: win

        implicitWidth: 600
        implicitHeight: 1600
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

                // A Divider above its header; no title, no header
                Section {
                    id: dividedSection

                    divided: true
                    title: "Divided"
                }

                Section {
                    id: plainSection

                    Rectangle {
                        id: plainContent

                        Layout.fillWidth: true
                        implicitHeight: 10
                        color: "gray"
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

            // A row takes its list's kind: two lines in a ListBox or a growable ScrollBox of two-line rows, one
            // in a ScrollBox that isn't a list
            RowLayout {
                width: 500

                ListBox {
                    id: tallList

                    lines: 2
                    values: ["a"]

                    delegate: ItemRow {
                        required property string modelData

                        width: ListView.view.width
                        title: modelData
                    }
                }

                ScrollBox {
                    grows: true
                    lines: 2

                    ItemRow {
                        id: tallScrollRow

                        title: "b"
                    }
                }

                ScrollBox {
                    lines: 2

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

                const kids = l => [...l.contentItem.children, ...(l.contentItem.children[0]?.children ?? [])].filter(c => c instanceof Rectangle);
                const xs = l => kids(l).map(c => Math.round(c.mapToItem(l, 0, 0).x));
                eq("button line: items together at the start", xs(bareButtons), [bareButtons.leftPadding, bareButtons.leftPadding + 20 + bareButtons.spacing]);
                eq("form actions: buttons together at the end", xs(bareActions), [Math.round(bareActions.width) - Theme.rowPadding - 40 - Theme.gap, Math.round(bareActions.width) - Theme.rowPadding - 20]);
                eq("section: header height", bareSection.header.height, Theme.headerHeight);
                eq("section: no gap above", root.top(bareSection.header, bareSection), 0);
                eq("section: alone, header and gap below", bareSection.implicitHeight, Theme.headerHeight + Theme.sectionGapBelow);
                eq("section: content under the gap", root.top(sectionContent, fullSection), Theme.headerHeight + Theme.sectionGapBelow);
                eq("section: its rows rowGap apart", root.top(sectionContent2, fullSection) - root.top(sectionContent, fullSection) - sectionContent.height, Theme.rowGap);
                const div = t.piece(dividedSection, Divider);
                eq("section: divided, the Divider over the header", [div?.visible, root.top(dividedSection.header, dividedSection)], [true, div?.height]);
                eq("section: not divided, no Divider", t.piece(fullSection, Divider)?.visible, false);
                eq("section: no title, no header", [plainSection.header.visible, root.top(plainContent, plainSection)], [false, 0]);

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
                eq("rows: two lines high in a ListBox and a growable ScrollBox of two-line rows, one elsewhere", [tallList.itemAtIndex(0)?.height, tallScrollRow.height, bodyRow.height], [Theme.rowHeightTall, Theme.rowHeightTall, Theme.rowHeight]);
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
                const f = root.firstLine();
                t.ok("open: the title wraps", openRow.titleWraps, "");
                for (const k of Object.keys(root.closed)) {
                    const y = root.top(f[k], openRow);
                    t.ok(`open: ${k} keeps its place`, Math.abs(y - root.closed[k]) < 0.5, `closed ${root.closed[k]}, open ${y}`);
                }
                const media = t.find(openRow, "media");
                t.ok("open: the media under the title", root.top(media, openRow) >= root.top(f.title, openRow) + f.title.height, `media ${root.top(media, openRow)}, title ${root.top(f.title, openRow)}+${f.title.height}`);
                openRow.expanded = false;
                return t.waitFor(() => openRow.height === Theme.rowHeight, 3000, "the row closed");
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

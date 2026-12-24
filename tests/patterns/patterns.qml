//@ pragma StateDir $BASE/myelin
// tests/patterns: the patterns driven through their methods (no synthetic input); FoldRow's menu host is a
// stand-in. SHOT: where to save a picture of a Menu with its submenu open.
import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.ui.controls
import qs.ui.patterns
import qs.services
import qs.testlib
import qs.theme
import qs.ui.widgets

ShellRoot {
    id: root

    property var pickedLog: []
    property var triggered: []
    property var foldPicked: []
    property var cappedPicked: []
    property var formCalls: []
    property var chosenLog: []
    property bool shotDone: false

    readonly property var subEntries: [
        {
            text: "Sub one"
        },
        {
            text: "Sub two"
        },
        {
            text: "Sub three",
            detail: "3"
        }
    ]
    // 0 Alpha, 1 a separator, 2 Bravo (disabled), 3 Charlie (checked),
    // 4 Delta (a submenu), 5 Echo
    readonly property var entries: [
        {
            text: "Alpha",
            icon: "check"
        },
        {
            isSeparator: true
        },
        {
            text: "Bravo",
            enabled: false
        },
        {
            text: "Charlie",
            checkState: Qt.Checked,
            detail: "80%"
        },
        {
            text: "Delta",
            hasChildren: true,
            kids: root.subEntries
        },
        {
            text: "Echo"
        }
    ]
    readonly property var longEntries: Array.from({
        length: 12
    }, (_, i) => ({
                text: `Entry ${i}`
            }))
    readonly property var foldItems: Array.from({
        length: 8
    }, (_, i) => ({
                text: `Item ${i + 1}`
            }))

    // A FoldRow's items for `max` and a dot: the seventh with a dot
    readonly property var dotItems: Array.from({
        length: 8
    }, (_, i) => ({
                text: `Item ${i + 1}`,
                dot: i === 6
            }))
    // A titled menu: "Play on" first, then a row with a dot
    readonly property var titledEntries: [
        {
            text: "Play on",
            isTitle: true
        },
        {
            text: "Speakers",
            detail: "playing",
            dot: true
        },
        {
            text: "Headphones",
            checkState: Qt.Checked
        }
    ]

    function eq(name: string, got: var, want: var): bool {
        return t.check(name, got, want);
    }

    function textOf(e: var): string {
        return e?.text ?? "";
    }

    // The FoldRow's items as drawn (its Loaders) and its "+n" chip
    function foldSlots(): var {
        return fold.slots;
    }
    // The hidden chip FoldRow measures "+n" by
    function moreWidth(): real {
        return fold.children.find(c => c instanceof Chip && !c.visible && c.text === "+" + fold.items.length).implicitWidth;
    }
    function moreChip(): var {
        return t.findAll(fold, x => x instanceof Chip && x.visible && x.text.startsWith("+") && x.parent === fold)[0] ?? null;
    }

    // How many items fold at `room`, worked out apart from FoldRow's own fold()
    function expectFolded(room: real): int {
        const w = fold.slots.map(s => s.implicitWidth);
        const may = [];
        for (let i = w.length - 1; i >= 0; i--) {
            if (fold.keep.indexOf(fold.items[i]) < 0)
                may.push(i);
        }
        const moreW = moreWidth();
        for (let k = 0; k <= may.length; k++) {
            const out = may.slice(0, k);
            let sum = 0, parts = 0;
            for (let i = 0; i < w.length; i++) {
                if (out.indexOf(i) < 0) {
                    sum += w[i];
                    parts++;
                }
            }
            if (k > 0) {
                sum += moreW;
                parts++;
            }
            sum += Math.max(0, parts - 1) * fold.spacing;
            if (sum <= room)
                return k;
        }
        return may.length;
    }

    function inView(box: var, item: var): bool {
        const y = item.mapToItem(box.flick.contentItem, 0, 0).y;
        return y >= box.contentY - 0.5 && y + item.height <= box.contentY + box.height + 0.5;
    }

    FloatingWindow {
        id: win

        implicitWidth: 900
        implicitHeight: 900
        visible: true
        color: Theme.ground

        Item {
            id: anchorItem

            x: 20
            y: 10
            width: 80
            height: 20
        }

        Rectangle {
            id: stage

            x: 0
            y: 0
            width: 640
            height: 320
            color: Theme.ground

            Menu {
                id: menu

                x: 20
                y: 40
                width: implicitWidth
                height: implicitHeight
                entries: root.entries
                childrenOf: e => e.kids ?? []
                trigger: e => root.triggered = root.triggered.concat([e.text])
                onPicked: e => root.pickedLog = root.pickedLog.concat([e.text])
            }
        }

        Menu {
            id: titled

            x: 660
            y: 160
            width: 220
            height: implicitHeight
            entries: root.titledEntries
        }

        // The island's menu host as FoldRow sees it (openMenu, closeMenu, menuSpec)
        QtObject {
            id: host

            property var menuSpec: null

            function openMenu(spec: var): void {
                menuSpec = spec;
            }

            function closeMenu(): void {
                menuSpec = null;
            }
        }

        FoldRow {
            id: capped

            x: 20
            y: 860
            width: 860
            max: 3
            items: root.dotItems
            keep: [root.dotItems[5]]
            menuHost: host
            onPicked: e => root.cappedPicked = root.cappedPicked.concat([e.text])
        }

        Menu {
            id: longMenu

            x: 660
            y: 20
            width: 200
            height: implicitHeight
            maxHeight: 120
            entries: root.longEntries
        }

        // A FoldRow the test makes and destroys
        Component {
            id: foldMaker

            FoldRow {
                x: 20
                y: 900
                width: 60
                items: root.foldItems
                menuHost: host
            }
        }

        FoldRow {
            id: fold

            x: 20
            y: 340
            width: 300
            items: root.foldItems
            keep: [root.foldItems[7]]
            onPicked: e => root.foldPicked = root.foldPicked.concat([e.text])
        }

        Column {
            x: 20
            y: 400
            width: 300

            Divider {
                id: divider

                width: parent.width
            }

            Box {
                id: box

                width: parent.width

                Rectangle {
                    id: boxRow1

                    Layout.fillWidth: true
                    implicitHeight: 30
                    color: "red"
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 30
                    color: "green"
                }
            }

            Box {
                id: headed

                width: parent.width
                kind: "open"

                head: ItemRow {
                    id: headRow

                    title: "Head"
                }

                Rectangle {
                    id: headedRow

                    Layout.fillWidth: true
                    implicitHeight: 30
                    color: "blue"
                }
            }

            Missing {
                id: missingOn

                width: parent.width
                tool: Tools.missing("cava", "The bar's synth needs it")
            }

            Missing {
                id: missingOff

                width: parent.width
                tool: Tools.missing("nmcli", "Wi-Fi needs NetworkManager")
            }

            PanelHeader {
                id: header

                width: parent.width
                title: "VPN"
                status: "Connected"
            }

            PanelHeader {
                id: tabbed

                width: parent.width
                tabs: [
                    Segmented {
                        model: ["One", "Two"]
                    }
                ]
            }

            // What ends a header on its controls keeps groupGap from the line: tabs as a part under a row (the
            // network panel's), a search field alone (Settings, Clipboard, Launcher)
            PanelHeader {
                id: tabsPart

                width: parent.width

                ItemRow {
                    lines: 2
                    title: "Wired"
                    subtitle: "Connected"
                }

                HeaderLine {
                    tabs: Segmented {
                        id: partTabs

                        Layout.fillWidth: true
                        tabs: true
                        model: ["Wi-Fi", "Bluetooth"]
                    }
                }
            }

            PanelHeader {
                id: searchHeader

                width: parent.width

                Field {
                    id: searchField

                    Layout.fillWidth: true
                }
            }

            // Parts: a row, then a chip; then a title line over a button line; then nothing
            PanelHeader {
                id: parted

                width: parent.width

                ItemRow {
                    id: partRow

                    title: "Wired"
                }

                Chip {
                    id: partChip

                    text: "A chip whose name is long enough to need more room than the line has to give it, so it elides"
                }
            }

            // Over a body that shows nothing (PanelView sets `ruled`): no line, no gap kept from it
            PanelHeader {
                id: unruled

                width: parent.width
                ruled: false

                ItemRow {
                    title: "Volume"
                }

                Chip {
                    id: unruledChip

                    text: "Output"
                }
            }

            PanelHeader {
                id: buttoned

                width: parent.width
                title: "Do not disturb"

                ButtonLine {
                    id: partButtons

                    Button {
                        text: "+1h"
                    }
                }
            }

            // A part that is neither a row nor a control (a pinned section), alone; a row alone
            PanelHeader {
                id: contentHeader

                width: parent.width

                Item {
                    id: contentPart

                    Layout.fillWidth: true
                    implicitHeight: 50
                }
            }

            PanelHeader {
                id: rowHeader

                width: parent.width

                ItemRow {
                    title: "Wired"
                }
            }

            // The end slot keeps a text that elides to the end share, a whole value at its width
            ItemRow {
                id: endTexts

                width: parent.width
                title: "Path"

                trailing: [
                    Label {
                        id: longEnd

                        text: "/a/path/long/enough/to/need/more/than/the/end/share/of/the/row/gives/it/so/it/elides"
                    },
                    Label {
                        id: wholeEnd

                        text: "12"
                        fit: "value"
                    }
                ]
            }

            PanelHeader {
                id: emptyHeader

                width: parent.width
            }

            FormField {
                id: field

                form: formObj
            }

            Choice {
                id: choice

                form: formObj
                options: [
                    {
                        value: "a",
                        label: "A"
                    },
                    {
                        value: "b",
                        label: "B"
                    }
                ]
                value: "b"
                onChosen: v => root.chosenLog = root.chosenLog.concat([v])
            }
        }

        ScrollBox {
            id: scroll

            x: 400
            y: 400
            width: 200
            room: 100

            Repeater {
                id: blocks

                model: 10

                Rectangle {
                    required property int index

                    Layout.fillWidth: true
                    implicitHeight: 40
                    color: index % 2 ? "grey" : "white"
                }
            }
        }
    }

    QtObject {
        id: formObj

        property bool busy: false

        function submit(): void {
            root.formCalls = root.formCalls.concat(["submit"]);
        }

        function cancel(): void {
            root.formCalls = root.formCalls.concat(["cancel"]);
        }

        function reveal(): void {
            root.formCalls = root.formCalls.concat(["reveal"]);
        }
    }

    Runner {
        id: t

        prefix: "patterns: "
        steps: [() => t.waitFor(() => fold.slots.length === 8 && fold.slots.every(s => s.implicitWidth > 0) && capped.slots.length === 8 && capped.slots.every(s => s.implicitWidth > 0) && scroll.height > 0, 5000, "the pieces laid out"), () => {
                titled.show(-1);
                const rows = t.pieces(titled, MenuRow);
                eq("menu title: opens on the checked row, not the title", titled.current, 2);
                eq("menu title: not usable", [titled.usable(0), titled.pick(0), titled.shown], [false, false, true]);
                titled.press(Qt.Key_Up);
                titled.press(Qt.Key_Up);
                eq("menu title: Up stops under it", titled.current, 1);
                const title = rows[0];
                const label = t.findAll(title, x => x instanceof Label && x.visible)[0] ?? null;
                eq("menu title: its text at the inset", label !== null ? Math.round(label.mapToItem(title, 0, 0).x) : -1, Theme.rowPadding);
                eq("menu title: shorter than a row", title.height < Theme.menuRowHeight, true);
                const dots = rows.map(r => t.findAll(r, x => x instanceof StatusDot && x.visible).length);
                eq("menu dot: on the row that has one", dots, [0, 1, 0]);
                titled.close();
                eq("fold max: the last ones past max fold, the kept stays", capped.folded.map(root.textOf), ["Item 3", "Item 4", "Item 5", "Item 7", "Item 8"]);
                eq("fold max: three show", capped.slots.filter(s => s.visible).length, 3);
                const more = t.findAll(capped, x => x instanceof Chip && x.visible && x.text.startsWith("+") && x.parent === capped)[0] ?? null;
                eq("fold max: +5", more?.text, "+5");
                eq("fold dot: +n has a dot for a folded one", more?.dot, true);
                eq("fold host: not lit while shut", more?.menuOpen, false);
                // +n opens the host's menu, not its own; lit while it shows
                more.clicked();
                eq("fold host: the host's menu under +n", [host.menuSpec?.anchorItem === more, (host.menuSpec?.entries ?? []).map(root.textOf)], [true, capped.folded.map(root.textOf)]);
                eq("fold host: its own menu stays shut", capped.menu.shown, false);
                eq("fold host: +n lit while it shows", more.menuOpen, true);
                host.menuSpec.onPick(capped.folded[1]);
                eq("fold host: a pick comes out of the row", root.cappedPicked, ["Item 4"]);
                more.clicked();
                eq("fold host: +n again closes it", [host.menuSpec, more.menuOpen], [null, false]);
                more.clicked();
                capped.visible = false;
                eq("fold host: hidden, its menu closes", host.menuSpec, null);
                capped.visible = true;
                const other = {
                    entries: []
                };
                host.openMenu(other);
                capped.visible = false;
                eq("fold host: hidden, another's menu stays", host.menuSpec === other, true);
                capped.visible = true;
                host.closeMenu();
                more.clicked();
                capped.max = Infinity;
                eq("fold max: no cap, all fit", capped.folded.length, 0);
                eq("fold host: nothing folded, its menu closes", host.menuSpec, null);
                const gone = foldMaker.createObject(win.contentItem);
                gone.openMore();
                eq("fold host: a made row's menu shows", host.menuSpec?.anchorItem?.parent === gone, true);
                gone.destroy();
                return t.waitFor(() => host.menuSpec === null, 3000, "a destroyed row's menu closed");
            }, () => {
                eq("fold host: the row gone, its menu closes", host.menuSpec, null);
            }, () => {
                menu.show(-1);
                eq("menu: open shows it", [menu.shown, menu.visible], [true, true]);
                eq("menu: opens on the checked entry", menu.current, 3);
                menu.press(Qt.Key_Up);
                eq("menu: Up skips a disabled entry and a separator", menu.current, 0);
                menu.press(Qt.Key_Up);
                eq("menu: Up at the top stays", menu.current, 0);
                menu.press(Qt.Key_Down);
                eq("menu: Down skips them too", menu.current, 3);
                menu.press(Qt.Key_Down);
                eq("menu: Down moves", menu.current, 4);
                menu.press(Qt.Key_Right);
                eq("menu: Right opens the submenu", [menu.submenu?.shown, (menu.submenu?.entries ?? []).map(root.textOf)], [true, ["Sub one", "Sub two", "Sub three"]]);
                eq("menu: the submenu starts on its first entry", menu.submenu?.current, 0);
                eq("menu: the submenu stands beside the menu", menu.submenu ? Math.round(menu.submenu.mapToItem(menu, 0, 0).x) : -1, Math.round(menu.width + Theme.menuGap));
                menu.press(Qt.Key_Down);
                eq("menu: keys move in the submenu", [menu.submenu?.current, menu.current], [1, 4]);
                return t.waitFor(() => menu.submenu?.height > 0, 3000, "the submenu laid out");
            }, () => {
                stage.grabToImage(r => {
                    r.saveToFile(Quickshell.env("SHOT"));
                    root.shotDone = true;
                });
                return t.waitFor(() => root.shotDone, 3000, "the picture");
            }, () => {
                menu.press(Qt.Key_Left);
                eq("menu: Left closes the submenu only", [menu.submenu, menu.shown, menu.current], [null, true, 4]);
                menu.press(Qt.Key_Right);
                menu.press(Qt.Key_Escape);
                eq("menu: Esc closes the submenu only", [menu.submenu, menu.shown], [null, true]);
                menu.press(Qt.Key_Escape);
                eq("menu: Esc then closes the menu", [menu.shown, menu.visible], [false, false]);
                menu.show(-1);
                menu.press(Qt.Key_Left);
                eq("menu: Left on a top menu does nothing (Qt's)", menu.shown, true);
                menu.close();
                menu.show(-1);
                eq("menu: a disabled entry can't be picked", [menu.pick(2), menu.shown, root.pickedLog], [false, true, []]);
                eq("menu: a separator can't be picked", [menu.pick(1), menu.shown, root.pickedLog], [false, true, []]);
                eq("menu: pick", [menu.pick(5), root.pickedLog, root.triggered, menu.shown], [true, ["Echo"], ["Echo"], false]);
                // Enter on a submenu entry opens it; Return in it picks
                menu.show(-1);
                menu.press(Qt.Key_Down);
                menu.press(Qt.Key_Return);
                eq("menu: Enter on a submenu entry opens it", [menu.submenu?.shown, menu.shown], [true, true]);
                menu.press(Qt.Key_Down);
                menu.press(Qt.Key_Return);
                eq("menu: a pick in the submenu", [root.pickedLog, root.triggered, menu.shown, menu.submenu], [["Echo", "Sub two"], ["Echo", "Sub two"], false, null]);
                longMenu.open(anchorItem);
                // (the menu's ListView as a ScrollBox: flick, contentY, scrolls)
                const ll = longMenu.contentItem;
                const lbox = {
                    flick: ll,
                    get contentY() {
                        return ll.contentY;
                    },
                    height: ll.height,
                    scrolls: ll.contentHeight > ll.height
                };
                eq("menu: stops at its maximum", [longMenu.height, lbox?.scrolls], [120, true]);
                for (let i = 0; i < 11; i++)
                    longMenu.press(Qt.Key_Down);
                const last = t.pieces(longMenu, MenuRow).find(r => r.entry.text === "Entry 10");
                eq("menu: the current row scrolls into view", [longMenu.current, lbox !== null && last !== undefined && root.inView(lbox, last)], [10, true]);
                longMenu.close();
            }, () => {
                const n = root.expectFolded(300);
                eq("fold: something folds at 300", n > 0, true);
                eq("fold: as few fold as fit", fold.folded.length, n);
                eq("fold: the last ones fold, the kept one stays", fold.folded.map(root.textOf), root.foldItems.slice(7 - n, 7).map(root.textOf));
                const more = root.moreChip();
                eq("fold: the +n chip counts them", more?.text, "+" + n);
                const shown = fold.slots.filter(s => s.visible);
                eq("fold: the rest shows", shown.length, 8 - n);
                eq("fold: it all fits the width", Math.max(...shown.map(s => s.x + s.width), more ? more.x + Math.max(more.width, root.moreWidth()) : 0) <= 300, true);
                const before = fold.slots[6 - n];
                eq("fold: +n stands where the first folded one was", more ? Math.round(more.x) : -1, Math.round(before.x + before.width + fold.spacing));
                eq("fold: the kept one after it", Math.round(fold.slots[7].x), more ? Math.round(more.x + root.moreWidth() + fold.spacing) : -1);
                more.clicked();
                eq("fold: +n opens a menu of the folded ones", [fold.menu.shown, (fold.menu.entries ?? []).map(root.textOf)], [true, fold.folded.map(root.textOf)]);
                fold.menu.pick(0);
                eq("fold: a pick from its menu", root.foldPicked, [fold.folded[0].text]);
                fold.width = 900;
                return t.waitFor(() => fold.folded.length === 0, 2000, "the row unfolded");
            }, () => {
                eq("fold: nothing folds when it all fits", [fold.folded.length, root.moreChip()], [0, null]);
                // The edge: exactly its own width fits, a px less doesn't
                fold.width = fold.implicitWidth;
                eq("fold: nothing folds at exactly its width", fold.folded.length, 0);
                fold.width = fold.implicitWidth - 1;
                eq("fold: a px less folds", fold.folded.length > 0, true);
                eq("divider: 8, a hairline, 8", divider.height, 2 * Theme.groupGap + 1);
                eq("divider: its line between the gaps", t.piece(divider, Hairline)?.y, Theme.groupGap);
                eq("box: nothing above its rows, a row's inset under them", box.height, 60 + Theme.rowGap + Theme.rowInset);
                const at = boxRow1.mapToItem(box, 0, 0);
                eq("box: the first row at its top edge, at the side", [at.x, at.y, boxRow1.width], [0, 0, box.width]);
                eq("box: a group's fill", box.color, Theme.fillSubtle);
                const head = headRow.mapToItem(headed, 0, 0);
                eq("box: its head at its top edge, as wide as the box, marked", [head.x, head.y, headRow.width, headRow.boxHead], [0, 0, headed.width, true]);
                eq("box: rows rowGap under its head", headedRow.mapToItem(headed, 0, 0).y, headRow.height + Theme.rowGap);
                eq("box: an open box is lit", headed.color, Theme.selection);
                const headFill = t.find(headRow, x => x instanceof SelectionFill);
                eq("box: its head's fill takes the box's corners", headFill?.radius, headed.radius);
                headed.opened = false;
                return t.waitFor(() => headed.height === headRow.height, 2000, "the head alone");
            }, () => {
                eq("box: folded, the head alone", headed.height, headRow.height);
                eq("box: closed, a plain row: no fill, its head not marked", [headed.color.a, headRow.boxHead], [0, false]);
                eq("box: closed, its head's fill a row's corners", t.find(headRow, x => x instanceof SelectionFill)?.radius, Theme.rowRadius);
                eq("scroll: stops at its room", [scroll.height, scroll.scrolls, scroll.contentY], [100, true, 0]);
                const row8 = blocks.itemAt(8);
                scroll.reveal(row8, false);
                eq("scroll: reveal brings an item into view", root.inView(scroll, row8), true);
                eq("scroll: as little as it takes", scroll.contentY, row8.y + row8.height - 100);
                scroll.reveal(0, false);
                eq("scroll: reveal of a y", scroll.contentY, 0);
                const row5 = blocks.itemAt(5);
                scroll.revealBy(row5, 0, 7);
                eq("scroll: revealBy keeps `below` px more under the item (a box's inset)", scroll.contentY, row5.y + row5.height + 7 - 100);
                scroll.reveal(0, false);
                const row3 = blocks.itemAt(3);
                scroll.reveal(row3, true);
                eq("scroll: a move key reveals room past it", scroll.contentY, Math.min(row3.y + row3.height + Math.min(scroll.ahead, (100 - 40) / 2) - 100, scroll.contentHeight - 100));
                const bar = t.piece(scroll, ScrollLane);
                eq("scroll: the bar in its lane", bar ? [bar.visible, Math.round(bar.x)] : null, [true, Math.round(scroll.width + Math.round((scroll.lane - bar.width) / 2))]);
                const flick = bar?.flick;
                const thumb = bar?.contentItem;
                const thumbY = thumb ? (bar.height - thumb.height) * (flick.contentY - flick.originY) / (flick.contentHeight - flick.height) : NaN;
                t.ok("scroll: the thumb where the view is", thumb !== null && Math.abs(thumb.y - thumbY) < 1, [thumb?.y, thumbY]);
                eq("scroll: the thumb as long as the view's share", thumb ? Math.round(thumb.height) : null, Math.round(Math.max(bar.width, bar.height * flick.height / flick.contentHeight)));
                eq("tools: missing() of a missing command", Tools.missing("cava", "The bar's synth needs it"), {
                    cmd: "cava",
                    text: "cava not found",
                    reason: "The bar's synth needs it"
                });
                eq("tools: missing() of one that is there", Tools.missing("nmcli", "x"), null);
                const es = t.piece(missingOn, EmptyState);
                eq("missing: shows the tool and what it costs", [missingOn.visible, es?.text, es?.reason], [true, "cava not found", "The bar's synth needs it"]);
                eq("missing: hidden while the tool is there", missingOff.visible, false);
                field.accepted();
                field.cancelled();
                eq("form: Enter submits, Esc cancels", root.formCalls, ["submit", "cancel"]);
                eq("form: the field is editable while the form isn't busy", field.readOnly, false);
                eq("choice: the value is current", choice.current, 1);
                choice.picked(0);
                eq("choice: a pick", root.chosenLog, ["a"]);
                formObj.busy = true;
                choice.picked(1);
                eq("choice: no pick while busy", root.chosenLog, ["a"]);
                eq("form: read-only while busy", field.readOnly, true);
                const titles = t.pieces(header, Label).map(l => [l.text, l.visible]);
                eq("header: title and status", titles, [["VPN", true], ["Connected", true]]);
                eq("header: a title with a status two lines high, a title alone one", [header.height, Math.round(partButtons.mapToItem(buttoned, 0, 0).y - Theme.groupGap)], [Theme.rowHeightTall, Theme.rowHeight]);
                const tabsBox = t.piece(tabbed, Segmented);
                const gapUnder = (item, h) => Math.round(h.height - item.mapToItem(h, 0, item.height).y);
                eq("header: tabs, as a title line or a part, and a search field alone keep groupGap from the line", [gapUnder(tabsBox, tabbed), gapUnder(partTabs, tabsPart), gapUnder(searchField, searchHeader)], [Theme.groupGap, Theme.groupGap, Theme.groupGap]);
                eq("header: a line of tabs as high as its tabs, groupGap under the row above", [Math.round(tabsBox.mapToItem(tabbed, 0, 0).y), Math.round(partTabs.mapToItem(tabsPart, 0, 0).y)], [Math.max(0, Math.round((Theme.rowHeight - tabsBox.height - Theme.groupGap) / 2)), Theme.rowHeightTall + Theme.groupGap]);
                const labels = t.pieces(header, Label);
                const top = Math.round(labels[0].mapToItem(header, 0, 0).y), bottom = Math.round(labels[1].mapToItem(header, 0, labels[1].height).y);
                t.ok("header: the title and status centred in it", Math.abs(top - (header.height - bottom)) <= 1, [top, bottom, header.height]);
                const at = (item, h) => Math.round(item.mapToItem(h, 0, 0).y);
                const lineAt = h => t.pieces(h, Hairline).filter(l => l.visible).map(l => [Math.round(l.mapToItem(h, 0, 0).y), Math.round(l.width)]);
                eq("header: parts groupGap apart, the chip on the row inset, groupGap above the line", [at(partRow, parted), at(partChip, parted) - Math.round(partRow.height), Math.round(partChip.mapToItem(parted, 0, 0).x), Math.round(parted.height - at(partChip, parted) - partChip.height)], [0, Theme.groupGap, Theme.rowPadding, Theme.groupGap]);
                eq("header: a long chip ends at the row inset", Math.round(partChip.width), Math.round(parted.width - 2 * Theme.rowPadding));
                eq("header: one line on the bottom pixel row, the full width", lineAt(parted), [[Math.round(parted.height) - 1, Math.round(parted.width)]]);
                eq("header: the button line groupGap under the title, groupGap above the line", [at(partButtons, buttoned) - Theme.rowHeight, Math.round(buttoned.height - at(partButtons, buttoned) - partButtons.height)], [Theme.groupGap, Theme.groupGap]);
                eq("header: a content part ending it keeps groupGap from the line, a row ends on it", [Math.round(contentHeader.height - at(contentPart, contentHeader) - contentPart.height), rowHeader.height], [Theme.groupGap, Theme.rowHeight]);
                eq("header: unruled, no line and the last part at its bottom", [lineAt(unruled).length, Math.round(unruled.height - at(unruledChip, unruled) - unruledChip.height)], [0, 0]);
                eq("row: an eliding end text the end share wide, a whole value its own width", [Math.round(longEnd.width), Math.round(wholeEnd.width)], [endTexts.endShare, Math.ceil(wholeEnd.implicitWidth)]);
                eq("header: no part, no height and no line", [emptyHeader.height, lineAt(emptyHeader).length], [0, 0]);
                eq("header: tabs take the title's place", [t.pieces(tabbed, Label)[0]?.parent.visible, t.piece(tabbed, Segmented)?.visible], [false, true]);
            }]
    }
}

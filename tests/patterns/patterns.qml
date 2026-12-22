//@ pragma StateDir $BASE/myelin
// The shared patterns of patterns/ (Menu with a title entry and a dot,
// FoldRow with max, a dot on +n and the island's menu through a stand-in
// host, Divider, Box, ScrollBox, Missing and Tools.missing, FormField and
// Choice, PanelHeader) in a copy of
// the installed shell, driven through their methods (no synthetic input).
// test.sh gives PATH a fake nmcli and no cava. SHOT: where to save a picture
// of a Menu with its submenu open.
import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.controls
import qs.patterns
import qs.services
import qs.testlib
import qs.theme
import qs.widgets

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

    // How many of the FoldRow's items fold at `room`: the fewest of the last
    // ones that may fold (keep stays) for which the rest, the "+n" chip and
    // the gaps fit; worked out apart from FoldRow's own fold()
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

    // The item is wholly in the ScrollBox's view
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

        // The picture: the menu with its submenu, room for both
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

        // The island's menu host as FoldRow sees it (IslandState's openMenu,
        // closeMenu, menuSpec)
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

        // A FoldRow made and destroyed by the test (its menu closes when it
        // goes)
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
                header: [
                    Chip {
                        text: "Head"
                    }
                ]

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
                // A title entry: the first line, at the inset, never current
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
                // A dot before a row's detail
                const dots = rows.map(r => t.findAll(r, x => x instanceof StatusDot && x.visible).length);
                eq("menu dot: on the row that has one", dots, [0, 1, 0]);
                titled.close();
                // FoldRow max: no more than 3 show, the kept one among them,
                // a dot on +n for a folded dot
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
                // Its menu closes when the row hides; another's stays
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
                // ... and when nothing is folded any more
                more.clicked();
                capped.max = Infinity;
                eq("fold max: no cap, all fit", capped.folded.length, 0);
                eq("fold host: nothing folded, its menu closes", host.menuSpec, null);
                // ... and when the row goes
                const gone = foldMaker.createObject(win.contentItem);
                gone.openMore();
                eq("fold host: a made row's menu shows", host.menuSpec?.anchorItem?.parent === gone, true);
                gone.destroy();
                return t.waitFor(() => host.menuSpec === null, 3000, "a destroyed row's menu closed");
            }, () => {
                eq("fold host: the row gone, its menu closes", host.menuSpec, null);
            }, () => {
                // Menu: opens with the checked entry current
                menu.show(-1);
                eq("menu: open shows it", [menu.shown, menu.visible], [true, true]);
                eq("menu: opens on the checked entry", menu.current, 3);
                // Up skips the disabled entry and the separator
                menu.press(Qt.Key_Up);
                eq("menu: Up skips a disabled entry and a separator", menu.current, 0);
                menu.press(Qt.Key_Up);
                eq("menu: Up at the top stays", menu.current, 0);
                menu.press(Qt.Key_Down);
                eq("menu: Down skips them too", menu.current, 3);
                menu.press(Qt.Key_Down);
                eq("menu: Down moves", menu.current, 4);
                // A submenu: Right opens it on its first entry
                menu.press(Qt.Key_Right);
                eq("menu: Right opens the submenu", [menu.submenu?.shown, (menu.submenu?.entries ?? []).map(root.textOf)], [true, ["Sub one", "Sub two", "Sub three"]]);
                eq("menu: the submenu starts on its first entry", menu.submenu?.current, 0);
                eq("menu: the submenu stands beside the menu", menu.submenu ? Math.round(menu.submenu.mapToItem(menu, 0, 0).x) : -1, Math.round(menu.width + Theme.gapSmall));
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
                // Picks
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
                // Past its maximum it scrolls, the current row in view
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
                // FoldRow at 300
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
                // Its menu has the folded ones; a pick comes out of the row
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
                // Divider: the gap, a hairline, the gap
                eq("divider: 8, a hairline, 8", divider.height, 2 * Theme.sectionLabelGap + 1);
                eq("divider: its line between the gaps", t.piece(divider, Hairline)?.y, Theme.sectionLabelGap);
                // Box: its padding above and below, none at the sides
                eq("box: padding above and below its rows", box.height, 60 + Theme.rowGap + 2 * Theme.groupPadding);
                const at = boxRow1.mapToItem(box, 0, 0);
                eq("box: the first row under the top padding, at the side", [at.x, at.y, boxRow1.width], [0, Theme.groupPadding, box.width]);
                eq("box: a group's fill", box.color, Theme.fillSubtle);
                eq("box: rows under a header of groupHeaderHeight", headedRow.mapToItem(headed, 0, 0).y, Theme.groupHeaderHeight);
                eq("box: an open box is lit", headed.color, Theme.selection);
                headed.opened = false;
                return t.waitFor(() => headed.height === Theme.groupHeaderHeight, 2000, "the header alone");
            }, () => {
                eq("box: folded, the header alone", headed.height, Theme.groupHeaderHeight);
                // ScrollBox: stops at its room, reveal() scrolls
                eq("scroll: stops at its room", [scroll.height, scroll.scrolls, scroll.contentY], [100, true, 0]);
                const row8 = blocks.itemAt(8);
                scroll.reveal(row8, false);
                eq("scroll: reveal brings an item into view", root.inView(scroll, row8), true);
                eq("scroll: as little as it takes", scroll.contentY, row8.y + row8.height - 100);
                scroll.reveal(0, false);
                eq("scroll: reveal of a y", scroll.contentY, 0);
                const row3 = blocks.itemAt(3);
                scroll.reveal(row3, true);
                eq("scroll: a move key reveals room past it", scroll.contentY, Math.min(row3.y + row3.height + Math.min(Theme.scrollAheadOneLine, (100 - 40) / 2) - 100, scroll.contentHeight - 100));
                const bar = t.piece(scroll, ScrollLane);
                eq("scroll: the bar in its lane", bar ? [bar.visible, Math.round(bar.x)] : null, [true, Math.round(scroll.width + Math.round((scroll.lane - bar.width) / 2))]);
                const flick = bar?.flick;
                const thumb = bar?.contentItem;
                const thumbY = thumb ? (bar.height - thumb.height) * (flick.contentY - flick.originY) / (flick.contentHeight - flick.height) : NaN;
                t.ok("scroll: the thumb where the view is", thumb !== null && Math.abs(thumb.y - thumbY) < 1, [thumb?.y, thumbY]);
                eq("scroll: the thumb as long as the view's share", thumb ? Math.round(thumb.height) : null, Math.round(Math.max(bar.width, bar.height * flick.height / flick.contentHeight)));
                return t.waitFor(() => Tools.checked, 10000, "the tool look-up");
            }, () => {
                // Tools.missing and Missing
                eq("tools: missing() of a missing command", Tools.missing("cava", "The bar's synth needs it"), {
                    cmd: "cava",
                    text: "cava not found",
                    reason: "The bar's synth needs it"
                });
                eq("tools: missing() of one that is there", Tools.missing("nmcli", "x"), null);
                const es = t.piece(missingOn, EmptyState);
                eq("missing: shows the tool and what it costs", [missingOn.visible, es?.text, es?.reason], [true, "cava not found", "The bar's synth needs it"]);
                eq("missing: hidden while the tool is there", missingOff.visible, false);
                // FormField and Choice through their form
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
                // PanelHeader
                const titles = t.pieces(header, Label).map(l => [l.text, l.visible]);
                eq("header: title and status", titles, [["VPN", true], ["Connected", true]]);
                eq("header: at least a row high", header.height >= Theme.rowHeight, true);
                eq("header: tabs take the title's place", [t.pieces(tabbed, Label)[0]?.parent.visible, t.piece(tabbed, Segmented)?.visible], [false, true]);
            }]
    }
}

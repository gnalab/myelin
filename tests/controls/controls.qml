//@ pragma StateDir $BASE/myelin
// tests/controls "pieces" phase: real pointer and key events through QtTest's TestCase, never run as a
// test case itself.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Templates as T
import QtTest
import Quickshell

import qs.ui.controls
import qs.ui.patterns
import qs.testlib
import qs.theme
import qs.ui.widgets

ShellRoot {
    id: root

    property var typedValues: []
    property var stepMoves: []
    property var chipEvents: []
    property var sliderMoves: []
    property var segPicks: []
    property int iconClicks: 0
    property int backs: 0
    property int browses: 0

    function eq(name: string, got: var, want: var): bool {
        return t.check(name, got, want);
    }
    function hex(c: color): string {
        return String(c);
    }
    // A number field reset: `value` from min..max by step, nothing typed
    function field(value: real, min: real, max: real, step: real): void {
        nf.cancel();
        nf.value = value;
        nf.min = min;
        nf.max = max;
        nf.step = step;
        nf.typing = true;
        typedValues = [];
    }
    function fill(item: Item): var {
        return t.find(item, x => x instanceof HoverFill);
    }
    function centre(item: Item): void {
        tc.mouseMove(item, item.width / 2, item.height / 2);
    }

    FloatingWindow {
        implicitWidth: 640
        implicitHeight: 480
        visible: true
        color: "black"

        // Holds the focus before a typing, to see it come back
        T.Control {
            id: holder

            focus: true
            width: 10
            height: 10
        }

        NumberField {
            id: nf

            x: 20
            y: 20
            unit: "%"
            onTyped: v => {
                value = v;
                root.typedValues = root.typedValues.concat([v]);
            }
        }

        Stepper {
            id: st

            x: 160
            y: 20
            min: 0
            max: 100
            step: 5
            onMoved: v => {
                value = v;
                root.stepMoves = root.stepMoves.concat([v]);
            }
        }

        IconButton {
            id: ib

            x: 20
            y: 70
            icon.name: "x"
            name: "Remove"
            onClicked: root.iconClicks++
        }

        IconButton {
            id: legacy

            x: 60
            y: 70
            icon.name: "x"
            kind: "secondary"
        }

        IconButton {
            id: confirmer

            x: 100
            y: 70
            icon.name: "trash-2"
            confirm: true
            confirmText: "Clear?"
            onConfirmed: root.iconClicks++
        }

        Chip {
            id: chip

            x: 20
            y: 110
            text: "Speakers"
            onClicked: root.chipEvents = root.chipEvents.concat(["clicked"])
            onOpened: root.chipEvents = root.chipEvents.concat(["opened"])
        }

        // Narrower than its text: elides, scrolls under the pointer
        Chip {
            id: longChip

            x: 260
            y: 400
            width: 160
            text: "GA102 High Definition Audio Controller Digital Stereo (HDMI)"
            icon.name: "monitor"
            chevron: true
        }

        Segmented {
            id: seg

            x: 20
            y: 150
            model: ["One", "Two", "Three"]
            onPicked: index => {
                current = index;
                root.segPicks = root.segPicks.concat([index]);
            }
        }

        Slider {
            id: sl

            x: 20
            y: 190
            width: 200
            onMoved: {
                level = value;
                root.sliderMoves = root.sliderMoves.concat([value]);
            }
        }

        Button {
            id: btn

            x: 260
            y: 190
            text: "Join"
        }

        // A search line: the field a header's part
        PanelHeader {
            id: searchLine

            x: 20
            y: 240
            width: 400

            Field {
                id: search

                glyph: "search"
                placeholder: "Search"
                onBack: root.backs++
            }
        }

        // A form's field: boxed by its place
        Form {
            x: 20
            y: 290
            width: 400

            Field {
                id: boxed

                onBrowseClicked: root.browses++
            }
        }

        // Places (Place.js), outside the window, in a line as a panel's body is: a form, a form's actions, a
        // row's end slot, a section title's end slot, a level row, a fold row
        Column {
            readonly property string place: "line"

            x: 700

            Form {
                id: formPlace

                width: 400

                FormRow {
                    label: "Pick"

                    Segmented {
                        id: formSeg

                        model: ["One", "Two"]
                    }

                    NumberField {
                        id: formNumber
                    }
                }

                FormActions {
                    id: actionsPlace

                    Button {
                        id: formButton

                        text: "Join"
                    }
                }
            }

            ItemRow {
                id: rowPlace

                width: 400
                lines: 1
                title: "Row"
                trailing: [
                    Button {
                        id: rowButton

                        text: "Cancel"
                    },
                    Segmented {
                        id: rowSeg

                        model: ["One", "Two"]
                    },
                    Field {
                        id: rowField
                    }
                ]
            }

            Section {
                width: 400
                title: "Section"
                trailing: Button {
                    id: sectionButton

                    text: "Add"
                }
            }

            LevelRow {
                id: levelPlace

                width: 400
                steps: ["Low", "High"]
                typing: true
            }

            FoldRow {
                id: foldPlace

                width: 400
                items: [
                    {
                        text: "Later"
                    }
                ]
                delegate: Button {
                    property var modelData

                    text: modelData?.text ?? ""
                }
            }
        }

        // A header outside any line (its own place)
        PanelHeader {
            id: headerPlace

            x: 700
            y: 300
            width: 400
            title: "Header"
            trailing: Button {
                id: titleButton

                text: "Edit"
            }

            Segmented {
                id: headerSeg

                model: ["One", "Two"]
            }

            ButtonLine {
                Button {
                    id: lineButton

                    text: "Clear"
                }
            }

            IconButton {
                id: headerConfirmer

                icon.name: "trash-2"
                confirm: true
                confirmText: "Clear?"
            }
        }

        // A form's actions outside a form
        FormActions {
            x: 700
            y: 440
            width: 400

            Button {
                id: looseActionsButton

                text: "Send"
            }
        }

        Button {
            id: loneButton

            x: 700
            y: 400
            text: "Alone"
        }

        Track {
            id: track

            x: 20
            y: 400
            width: 200
            value: 0.5
        }

        HoverFill {
            id: hf

            visible: false
        }

        TestCase {
            id: tc

            name: "controls"
            when: false
        }
    }

    Runner {
        id: t

        prefix: "pieces: "
        steps: [() => t.waitFor(() => nf.width > 0 && st.width > 0 && search.width > 0, 5000, "the controls laid out"), () => {
                field(50, 0, 100, 5);
                holder.forceActiveFocus();
                // (it has the focus already: the reason is set, as a Tab gives it)
                holder.focusReason = Qt.TabFocusReason;
                eq("number: Tab passes the shown number by", t.piece(nf, T.TextField)?.activeFocusOnTab, false);
                const nrow = t.find(nf, x => x instanceof Row);
                const ntext = t.piece(nf, T.TextField);
                const nunit = t.find(nf, x => x instanceof Label && x.visible);
                eq("number: as wide as its text, the text on its right edge", [nf.implicitWidth, nrow.x + nrow.width], [nrow.implicitWidth, nf.width]);
                eq("number: an end value's look, the unit's too (secondary, tabular, dim)", [ntext.font.pixelSize, String(ntext.color), nunit?.role, nunit?.tabular, String(nunit?.color)], [Theme.textRoles.secondary.size, String(Theme.textRoles.secondary.ink), "secondary", true, String(Theme.textRoles.secondary.ink)]);
                // (The digits' middle on the control's: view-options, where the unit's line box is taller)
                eq("number: the unit on the digits' baseline", Math.round(nunit.mapToItem(nf, 0, nunit.baselineOffset).y), Math.round(ntext.mapToItem(nf, 0, ntext.baselineOffset).y));
                const sf = t.piece(st, NumberField);
                const srow = t.find(sf, x => x instanceof Row);
                t.ok("stepper: its value centred between - and +", Math.abs(srow.x + srow.width / 2 - sf.width / 2) <= 0.5, [srow.x, srow.width, sf.width]);
                nf.type("35");
                eq("number: typing", nf.editing, true);
                const box = t.find(nf, x => x instanceof Rectangle && x.visible && x.border.width > 0);
                eq("number: the typing box typingInset past the text at the sides, the text where it was, its size kept", box ? [box.x, box.width, nrow.x + nrow.width, ntext.font.pixelSize] : null, [nrow.x - Theme.typingInset, nrow.width + 2 * Theme.typingInset, nf.width, Theme.textRoles.secondary.size]);
                tc.keyClick(Qt.Key_Return);
                eq("number: Enter takes 35", typedValues, [35]);
                eq("number: the value", nf.value, 35);
                eq("number: typing ends", nf.editing, false);
                eq("number: the focus back", holder.activeFocus, true);
                eq("number: ... with its Tab reason (its ring shows again)", holder.focusReason, Qt.TabFocusReason);
                field(50, 0, 100, 5);
                nf.type("999");
                tc.keyClick(Qt.Key_Return);
                eq("number: 999 clamps to the maximum", typedValues, [100]);
                field(50, 0, 100, 5);
                nf.type("-20");
                tc.keyClick(Qt.Key_Return);
                eq("number: below the minimum gives it", typedValues, [0]);
                // Snapped to a multiple of the step, decimals kept clean
                field(50, 0, 100, 5);
                nf.type("37");
                tc.keyClick(Qt.Key_Return);
                eq("number: 37 snaps to 35 (step 5)", typedValues, [35]);
                field(1, 0.5, 2, 0.05);
                nf.type("1,234");
                tc.keyClick(Qt.Key_Return);
                eq("number: 1,234 snaps to 1.25 (step 0.05)", typedValues, [1.25]);
                // Esc and a non-number leave it; focus loss takes the number, as Enter does
                field(40, 0, 100, 5);
                nf.type("80");
                tc.keyClick(Qt.Key_Escape);
                eq("number: Esc types nothing", typedValues, []);
                eq("number: Esc leaves the value", nf.value, 40);
                eq("number: Esc ends typing", nf.editing, false);
                nf.type("80");
                holder.forceActiveFocus();
                eq("number: focus loss takes the number", typedValues, [80]);
                eq("number: focus loss ends typing", nf.editing, false);
                eq("number: the focus where it went", holder.activeFocus, true);
                field(40, 0, 100, 5);
                nf.type("-");
                holder.forceActiveFocus();
                eq("number: focus loss on no number types nothing", typedValues, []);
                eq("number: and shows the value again", t.find(nf, x => x instanceof TextInput)?.text, "40");
                nf.type("");
                tc.keyClick(Qt.Key_Return);
                eq("number: Enter on no number types nothing", typedValues, []);
                eq("number: and ends typing", nf.editing, false);
                nf.typing = false;
                nf.edit();
                eq("number: no typing without `typing`", nf.editing, false);
                nf.typing = true;
                // A click types, Enter on the focused field too
                tc.mouseClick(nf, nf.width / 2, nf.height / 2);
                eq("number: a click types", nf.editing, true);
                tc.keyClick(Qt.Key_Escape);
                nf.forceActiveFocus();
                tc.keyClick(Qt.Key_Return);
                eq("number: Enter types", nf.editing, true);
                nf.cancel();
            }, () => {
                // Stepper: Enter types the value; Left and Right stay in the text while typing
                st.value = 50;
                stepMoves = [];
                st.forceActiveFocus();
                tc.keyClick(Qt.Key_Return);
                eq("stepper: Enter types", st.editing, true);
                const field = t.piece(st, NumberField);
                field.type("7");
                tc.keyClick(Qt.Key_Left);
                tc.keyClick(Qt.Key_Left);
                tc.keyClick(Qt.Key_Right);
                tc.keyClick(Qt.Key_Right);
                eq("stepper: no step while typing", stepMoves, []);
                tc.keyClick(Qt.Key_Return);
                eq("stepper: a typed 7 moves to 5 (step 5)", stepMoves, [5]);
                eq("stepper: the focus back on the stepper", st.activeFocus, true);
                tc.keyClick(Qt.Key_Right);
                eq("stepper: Right steps after typing", stepMoves, [5, 10]);
                const buttons = t.pieces(st, IconButton);
                eq("stepper: two IconButtons", buttons.length, 2);
                eq("stepper: no fill at rest", buttons.map(b => b.background.color.a), [0, 0]);
            }, () => {
                holder.forceActiveFocus();
                tc.mouseMove(nf, 1, 1);
                eq("iconbutton: no fill at rest", ib.background.color.a, 0);
                eq("iconbutton: no hover fill at rest", fill(ib).shown, false);
                eq("iconbutton: a legacy kind is plain", [legacy.background.color.a, legacy.lit], [0, false]);
                centre(ib);
                return t.waitFor(() => fill(ib).shown, 2000, "the hover fill");
            }, () => {
                eq("iconbutton: hover shows the disc", fill(ib).shown, true);
                tc.mouseMove(nf, 1, 1);
                ib.active = true;
                eq("iconbutton: active is the accent disc", hex(ib.background.color), hex(Theme.accentSoft));
                ib.active = false;
                ib.kind = "active";
                eq("iconbutton: kind active is lit", hex(ib.background.color), hex(Theme.accentSoft));
                ib.kind = "plain";
                tc.mouseClick(ib, ib.width / 2, ib.height / 2);
                eq("iconbutton: a click", iconClicks, 1);
                // confirm: the first click arms, the second clicks
                tc.mouseClick(confirmer, confirmer.width / 2, confirmer.height / 2);
                eq("iconbutton: confirm arms", [confirmer.armed, iconClicks], [true, 1]);
                return t.waitFor(() => confirmer.width > Theme.controlHeight, 2000, "the confirm button");
            }, () => {
                tc.mouseClick(confirmer, confirmer.width - 5, confirmer.height / 2);
                eq("iconbutton: the armed click fires", [confirmer.armed, iconClicks], [false, 2]);
                eq("chip: control height", chip.height, Theme.controlHeight);
                chipEvents = [];
                tc.mouseClick(chip, chip.width / 2, chip.height / 2);
                eq("chip: a click without chevron", chipEvents, ["clicked"]);
                chip.chevron = true;
                chipEvents = [];
                tc.mouseClick(chip, chip.width / 2, chip.height / 2);
                eq("chip: a click with chevron opens", chipEvents.slice().sort(), ["clicked", "opened"]);
                eq("chip: not lit", hex(chip.background.color), hex(Theme.fill));
                chip.menuOpen = true;
                eq("chip: lit while its menu is open", hex(chip.background.color), hex(Theme.accentSoft));
                chip.menuOpen = false;
                // Narrower than its text: the text elides; icon and chevron keep their size
                const name = t.piece(longChip, ScrollingLabel);
                eq("chip: a long text is wider than the chip", longChip.implicitWidth > longChip.width, true);
                eq("chip: the text gets what the rest leaves", Math.round(name.width), Math.round(longChip.width - 2 * Theme.chipPadding - longChip.restWidth));
                eq("chip: the long text is cut short", name.truncated, true);
                const chev = t.findAll(longChip, x => x instanceof Icon && x.visible && x.name === "chevron-down")[0] ?? null;
                eq("chip: the chevron stays inside", chev !== null && chev.mapToItem(longChip, chev.width, 0).x <= longChip.width - Theme.chipPadding + 0.5, true);
                eq("chip: still, away from the pointer", name.scrolling, false);
                tc.mouseMove(longChip, longChip.width - 4, longChip.height / 2);
                return t.waitFor(() => name.scrolling, 2000, "the long chip's text to scroll");
            }, () => {
                eq("chip: the long text scrolls under the pointer", t.piece(longChip, ScrollingLabel).scrolling, true);
                tc.mouseMove(longChip, longChip.width + 200, longChip.height + 200);
                eq("button: a secondary button's border", hex(btn.background.border.color), hex(Theme.fillStrong));
                // Segmented: Left and Right step within the ends, the ring shown until the pointer picks
                const segs = t.findAll(seg, x => x.label !== undefined && x.checked !== undefined);
                tc.mouseClick(segs[1], segs[1].width / 2, segs[1].height / 2);
                eq("segmented: a click picks", [segPicks, segs.map(x => x.checked)], [[1], [false, true, false]]);
                seg.forceActiveFocus(Qt.TabFocusReason);
                tc.keyClick(Qt.Key_Right);
                tc.keyClick(Qt.Key_Right);
                tc.keyClick(Qt.Key_Left);
                eq("segmented: keys step, not past the end", segPicks, [1, 2, 1]);
                const segRing = t.find(seg, x => x instanceof FocusRing);
                eq("segmented: the ring with the keys", segRing?.shown, true);
                tc.mouseClick(segs[0], segs[0].width / 2, segs[0].height / 2);
                eq("segmented: the pointer hides it", [segRing?.shown, segPicks], [false, [1, 2, 1, 0]]);
                eq("segmented: row height", seg.height, Theme.controlHeight);
                eq("segmented: three fit", seg.fits, true);
                seg.model = ["1", "2", "3", "4", "5"];
                eq("segmented: five don't fit", seg.fits, false);
                seg.model = ["One", "Two"];
                seg.tabs = true;
                eq("segmented: tabs stretch", seg.stretch, true);
            }, () => {
                sl.steps = 3;
                sl.level = 0;
                sliderMoves = [];
                tc.mouseClick(sl, sl.width * 0.4, sl.height / 2);
                eq("slider: a press snaps to the nearest step", sliderMoves, [0.5]);
                sl.stepBy(1);
                eq("slider: a step up", sl.level, 1);
                sl.stepBy(1);
                eq("slider: no step past the end", sliderMoves, [0.5, 1]);
                sl.stepBy(-2);
                eq("slider: two steps down", sl.level, 0);
                eq("slider: a tick per step", t.findAll(sl, x => x.index !== undefined && x.height === Theme.sliderTickHeight).length, 3);
                // A drag emits `moved` only on reaching another step (a view runs its command on each)
                sliderMoves = [];
                tc.mousePress(sl, sl.width * 0.05, sl.height / 2);
                for (const f of [0.1, 0.15, 0.2, 0.3, 0.35])
                    tc.mouseMove(sl, sl.width * f, sl.height / 2, -1, Qt.LeftButton);
                tc.mouseRelease(sl, sl.width * 0.35, sl.height / 2);
                eq("slider: a stepped drag moves once per step reached", sliderMoves, [0.5]);
                sl.level = 0;
                sl.steps = 0;
                sliderMoves = [];
                tc.mouseClick(sl, sl.width * 0.33, sl.height / 2);
                eq("slider: no steps, a click in whole percents", sliderMoves, [0.33]);
                sl.level = 0.33;
                sl.stepBy(1);
                eq("slider: a key by its step", Math.round(sl.level * 100), 38);
                sl.level = 2;
                eq("slider: a level past `to` fills the track", t.find(sl, x => x instanceof Track)?.value >= 1, true);
                // A notch up raises it by its step, with natural scrolling (inverted deltas) too
                sl.level = 0.5;
                sl.wheel({
                    angleDelta: Qt.point(0, 120),
                    inverted: false
                });
                eq("slider: a wheel notch up raises it", Math.round(sl.level * 100), 55);
                sl.wheel({
                    angleDelta: Qt.point(0, -120),
                    inverted: true
                });
                eq("slider: natural scrolling: up raises it too", Math.round(sl.level * 100), 60);
                tc.mouseWheel(sl, sl.width / 2, sl.height / 2, 0, -120);
                eq("slider: a wheel event down lowers it", Math.round(sl.level * 100), 55);
                eq("button: row height", btn.height, Theme.controlHeight);
                // Place.js: the container gives the size, the control only reads it
                const heights = list => list.map(c => c.implicitHeight);
                eq("place: in a form and its actions the form size", heights([formSeg, formNumber, formButton]), [Theme.formHeight, Theme.formHeight, Theme.formHeight]);
                eq("place: a form's actions on their own the form size", looseActionsButton.implicitHeight, Theme.formHeight);
                eq("place: in a row's end slot the row size", heights([rowButton, rowSeg]), [Theme.controlHeight, Theme.controlHeight]);
                eq("place: a level row's controls the row size", heights([t.piece(levelPlace, Segmented), levelPlace.field]), [Theme.controlHeight, Theme.controlHeight]);
                eq("place: a fold row a row high, its buttons the row size", [foldPlace.implicitHeight, t.piece(foldPlace, Button)?.implicitHeight], [Theme.rowHeight, Theme.controlHeight]);
                eq("place: a header's part the form size", headerSeg.implicitHeight, Theme.formHeight);
                eq("place: a header's title line end, a line of buttons and a section title's end the row size", heights([titleButton, lineButton, sectionButton]), [Theme.controlHeight, Theme.controlHeight, Theme.controlHeight]);
                eq("place: an IconButton's confirm button at the IconButton's size in a header", headerConfirmer.confirmButton?.implicitHeight, Theme.controlHeight);
                eq("place: nothing above, the row size", loneButton.implicitHeight, Theme.controlHeight);
                eq("place: a field in a form boxed, in a row inline", [boxed.boxed, rowField.boxed], [true, false]);
                t.ok("place: an inline field its text's height", rowField.implicitHeight < Theme.controlHeight && rowField.implicitHeight > 0, rowField.implicitHeight);
                rowField.boxed = true;
                eq("place: a field boxed in a row the row size", rowField.implicitHeight, Theme.controlHeight);
                rowField.boxed = false;
                // Re-parented: the size follows, and back
                rowButton.parent = actionsPlace;
                eq("place: a row's button moved into a form's actions takes the form size", [rowButton.place, rowButton.implicitHeight], ["form", Theme.formHeight]);
                formButton.parent = rowPlace;
                eq("place: a form's button moved into a row takes the row size", [formButton.place, formButton.implicitHeight], ["row", Theme.controlHeight]);
                headerSeg.parent = rowPlace;
                eq("place: a header's part moved into a row takes the row size", headerSeg.implicitHeight, Theme.controlHeight);
                headerSeg.parent = formPlace;
                eq("place: ... and into a form the form size", headerSeg.implicitHeight, Theme.formHeight);
                loneButton.parent = headerPlace;
                eq("place: a lone button moved into a header takes the form size", loneButton.implicitHeight, Theme.formHeight);
                const input = t.find(search, x => x.cursorPosition !== undefined);
                eq("field: the search line's height", searchLine.height, Theme.rowHeight);
                t.ok("field: the text a line tall", input.height >= input.contentHeight && input.contentHeight > 0, [input.height, input.contentHeight]);
                t.ok("number: its text a line tall", t.find(nf, x => x instanceof TextInput).height > 0);
                eq("field: the text on the text column", Math.round(input.mapToItem(searchLine, 0, 0).x), Theme.rowPadding + Theme.rowIconSize + Theme.rowPadding);
                const glyph = t.find(search, x => x instanceof Icon && x.visible);
                const mid = glyph.mapToItem(searchLine, glyph.width / 2, 0).x;
                t.ok("field: the glyph centred in the lead column (to a pixel)", Math.abs(mid - (Theme.rowPadding + Theme.rowIconSize / 2)) <= 1, mid);
                eq("field: no back button", t.pieces(search, IconButton).filter(b => b.visible).length, 0);
                search.backTo = "Firefox";
                const back = t.pieces(search, IconButton).find(b => b.visible);
                eq("field: the back button", back?.name, "Back to Firefox");
                tc.mouseClick(back, back.width / 2, back.height / 2);
                eq("field: back", backs, 1);
                eq("field: the boxed height", boxed.height, Theme.formHeight);
                const box = t.find(boxed, x => x.border !== undefined && x.radius === Theme.controlRadius);
                eq("field: the box's corners", box?.radius, Theme.controlRadius);
                eq("field: boxed, its text on the row inset", Math.round(t.piece(boxed, T.TextField)?.mapToItem(box, 0, 0).x ?? -1), Theme.rowPadding);
                eq("field: no Browse", t.pieces(boxed, Button).filter(b => b.visible).length, 0);
                boxed.browse = true;
                const browse = t.pieces(boxed, Button).find(b => b.visible);
                eq("field: Browse at the form height", browse?.height, Theme.formHeight);
                return t.waitFor(() => box.width < boxed.width - browse.width, 2000, "the box to leave Browse its room");
            }, () => {
                const browse = t.pieces(boxed, Button).find(b => b.visible);
                tc.mouseClick(browse, browse.width / 2, browse.height / 2);
                eq("field: Browse clicked", browses, 1);
                eq("track: a pill", track.radius, track.height / 2);
                eq("hoverfill: the hover level", hex(hf.color), hex(Theme.hover));
                hf.pressed = true;
                eq("hoverfill: the press shade", hex(hf.color), hex(Theme.pressShade));
            }]
    }
}

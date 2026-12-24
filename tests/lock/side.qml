//@ pragma UseQApplication
//@ pragma StateDir $BASE/myelin
// SideStrip on output "X" and Compositor.stepWorkspace over FakeCompositorIpc as Niri (records focus
// requests): a step goes to the next or previous dot of that output only, nothing past either end; the
// wheel steps once per notch (a second notch at once is dropped); a click focuses the dot under it; a
// fullscreen window on X hides the strip, one on another output doesn't.
import QtQuick
import QtTest
import Quickshell

import qs.island.surfaces
import qs.services
import qs.testlib
import qs.theme

ShellRoot {
    id: root

    readonly property var wsX: [
        {
            id: 11,
            index: 1,
            output: "X",
            active: false,
            urgent: false,
            empty: false
        },
        {
            id: 12,
            index: 2,
            output: "X",
            active: true,
            urgent: false,
            empty: false
        },
        {
            id: 13,
            index: 3,
            output: "X",
            active: false,
            urgent: false,
            empty: false
        },
        {
            id: 14,
            index: 4,
            output: "X",
            active: false,
            urgent: false,
            empty: false
        },
        {
            id: 21,
            index: 1,
            output: "Y",
            active: true,
            urgent: false,
            empty: false
        }
    ]

    SideStrip {
        id: strip

        screen: Quickshell.screens[0] ?? null
        output: "X"
    }

    TestCase {
        id: input

        name: "side"
        when: false
    }

    // The ids focused since the last clear
    function focused(): var {
        return Niri.calls.filter(c => c[0] === "focusWorkspace").map(c => c[1]);
    }
    function dot(id: int): var {
        return t.find(strip.contentItem, it => it.modelData !== undefined && it.modelData !== null && it.modelData.id === id);
    }

    Runner {
        id: t

        prefix: "side: "
        steps: [() => {
                Niri.workspaces = root.wsX;
                Compositor.stepWorkspace("X", 1);
                Compositor.stepWorkspace("X", -1);
                Compositor.stepWorkspace("Y", 1);
                Niri.workspaces = root.wsX.map(w => Object.assign({}, w, {
                        active: w.id === 14
                    }));
                Compositor.stepWorkspace("X", 1);
                Compositor.stepWorkspace("X", -1);
                Niri.workspaces = root.wsX;
                t.check("stepWorkspace: X next, X previous, Y next (none), X past the end (none), X previous from the end", root.focused(), [13, 11, 13]);
                Niri.calls = [];
                return t.waitFor(() => strip.visible, 3000, "the strip");
            }, () => {
                const s = strip.contentItem;
                input.mouseWheel(s, s.width / 2, s.height / 2, 0, -120);
                input.mouseWheel(s, s.width / 2, s.height / 2, 0, -120);
                return t.hold(400);
            }, () => {
                const s = strip.contentItem;
                input.mouseWheel(s, s.width / 2, s.height / 2, 0, 120);
                return t.waitFor(() => root.focused().length >= 2, 2000, "the wheel's steps");
            }, () => t.hold(200), () => {
                t.check("wheel: down (the next), down at once (dropped), up later (the previous)", root.focused(), [13, 11]);
                Niri.calls = [];
                const d = root.dot(13);
                t.ok("dot 13 found", d !== null, null);
                input.mouseClick(d, d.width / 2, d.height / 2);
                return t.waitFor(() => root.focused().length > 0, 2000, "the click's focus");
            }, () => {
                t.check("click on dot 13: focuses it", root.focused(), [13]);
                // The side strip's dots by their place: side sizes, unscaled; the active one muted
                const idle = t.find(strip.contentItem, it => it.modelData?.active === false), active = t.find(strip.contentItem, it => it.modelData?.active === true);
                const dots = idle?.parent ?? null;
                t.check("dots: the side's sizes", [idle?.height, idle?.width, active?.width, dots?.spacing, String(active?.color)], [Theme.sideDotSize, Theme.sideDotSize, 3 * Theme.sideDotSize, Theme.sideDotSpacing, String(Theme.sideDotActive)]);
                Niri.fullscreenOutputs = ["X"];
                t.ok("fullscreen on X: hidden", strip.visible === false, strip.visible);
                Niri.fullscreenOutputs = ["Y"];
                t.ok("fullscreen on Y: shown", strip.visible === true, strip.visible);
                Niri.fullscreenOutputs = [];
            }]
    }
}

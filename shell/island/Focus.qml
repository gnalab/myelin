pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.services

// Keyboard focus for a pinned island and for the island's menu. niri gives a layer surface exclusive
// keyboard focus only on the focused output, so a keybind on another monitor moves the focus to the
// island's; the output is remembered and gets the focus back when the pinned state ends (or the menu over
// an unpinned state closes). Focus does not pin: open() and toggle() pin through IslandState first.
// Until its first caller creates it, focusReturn and Compositor.restoreTarget are "": nothing to give back.
Singleton {
    id: root

    // The output island() took the focus from; "": none
    property string focusReturn: ""

    function open(mode: string): void {
        IslandState.open(mode, false);
        island();
    }

    function toggle(): void {
        IslandState.toggle();
        island();
    }

    // After a pin or the menu opened: the focus to the island's monitor when another has it, that output
    // remembered for back()
    function island(): void {
        const name = IslandState.output;
        if ((IslandState.pinned || IslandState.menuShown) && name !== "" && Compositor.focusedOutput !== "" && Compositor.focusedOutput !== name) {
            focusReturn = Compositor.focusedOutput;
            Compositor.focusOutput(name);
        }
    }

    // Pinned again while the focus was on its way back: the island takes the keyboard back. Without this the
    // focus would arrive on the other monitor and leave the open island without the keyboard.
    function keep(): void {
        const target = Compositor.restoreTarget;
        if (target === "")
            return;
        const sent = Compositor.cancelRestore();
        focusReturn = target;
        const name = IslandState.output;
        if (sent && name !== "")
            Compositor.focusOutput(name);
    }

    // The pinned island (or an unpinned one's menu) closed: focus back to the output island() took it from,
    // and the compositor focuses its active window. Without it the focus would stay on the window under the
    // island (a paste would land there). Not after a click on another monitor (its catcher clears
    // focusReturn), when a bind moved the focus off the island's monitor, or when that output is gone.
    function back(): void {
        const target = focusReturn;
        focusReturn = "";
        const name = IslandState.output;
        if (target !== "" && Compositor.focusedOutput === name && hasOutput(target))
            Compositor.restoreFocus(target);
    }

    function hasOutput(name: string): bool {
        for (const s of Quickshell.screens) {
            if (s.name === name)
                return true;
        }
        return false;
    }

    Connections {
        target: IslandState

        function onPinnedChanged(): void {
            if (!IslandState.pinned)
                root.back();
            else
                root.keep();
        }

        // The menu over an unpinned state closed: the focus goes back as on a close
        function onMenuShownChanged(): void {
            if (!IslandState.menuShown && !IslandState.pinned)
                root.back();
        }
    }
}

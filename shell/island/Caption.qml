pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.services
import qs.theme

// The caption slot, the island's only tooltip: a hovered item names itself in the bar's centre in place of
// the clock (BarCaption draws it), through a CaptionSource (which also hides on destruction). It shows
// after captionDelay of hover; while one shows (or waits to go), another show() swaps at once; the clock
// returns captionReturn after the last hide(). hide() from anyone but the owner does nothing. Resets when
// the island leaves the bar and its panels; nothing with bar.caption off.
Singleton {
    id: root

    property bool active: false
    // icon (a Lucide name, an image URL, or ""), name (ink), detail (dim, after " · "). Kept after a reset,
    // so the caption fades out as it was.
    property string icon: ""
    property string name: ""
    property string detail: ""
    // As drawn after elision, icon included (BarCaption sets it)
    property real contentWidth: 0

    // Shows or waits for captionDelay; null for none
    property var owner: null
    property var pending: null

    readonly property bool enabled: Settings.values.bar.caption

    onEnabledChanged: if (!enabled)
        reset()

    // Or updates it if it is the one showing or waiting
    function show(owner: var, icon: string, name: string, detail: string): void {
        if (!enabled || IslandState.rank(IslandState.mode) < 2)
            return;
        if (active) {
            delay.stop();
            back.stop();
            pending = null;
            root.owner = owner;
            set(icon, name, detail);
            return;
        }
        const waiting = pending !== null && pending.owner === owner;
        pending = {
            owner: owner,
            icon: icon,
            name: name,
            detail: detail
        };
        if (!waiting)
            delay.restart();
    }

    // Its caption goes after captionReturn, or stops waiting
    function hide(owner: var): void {
        if (active && root.owner === owner)
            back.restart();
        else if (pending !== null && pending.owner === owner) {
            delay.stop();
            pending = null;
        }
    }

    // Back to the clock at once
    function reset(): void {
        delay.stop();
        back.stop();
        pending = null;
        owner = null;
        active = false;
    }

    function set(icon: string, name: string, detail: string): void {
        root.icon = icon;
        root.name = name;
        root.detail = detail;
    }

    // Peeks and rest have no bar
    Connections {
        target: IslandState

        function onModeChanged(): void {
            if (IslandState.rank(IslandState.mode) < 2)
                root.reset();
        }
    }

    Timer {
        id: delay

        interval: Theme.captionDelay
        onTriggered: {
            const p = root.pending;
            if (p === null)
                return;
            root.pending = null;
            root.owner = p.owner;
            root.set(p.icon, p.name, p.detail);
            root.active = true;
        }
    }

    Timer {
        id: back

        interval: Theme.captionReturn
        onTriggered: root.reset()
    }
}

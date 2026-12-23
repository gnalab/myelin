pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import qs.registry
import qs.services
import qs.theme

// What the island shows; IPC, hover and events go through here. A state is
// pinned (opened on purpose: takes the keyboard, closes on Escape, a click
// outside or a while after the pointer left) or hover-opened (the bar). A
// peek is one event for a moment; Peeks decides which event peeks.
Singleton {
    id: root

    // Known modes (registry/Views.qml); "peek" opens only through peek()
    readonly property var modes: Views.modes

    property string mode: "rest"
    readonly property bool expanded: mode !== "rest"

    // How the island moves into the mode (open, close, switch, peek, swap, then
    // resize once the morph is over). Only go() writes it, always before the
    // mode: a Behavior reads its duration when its target moves.
    property string motion: "resize"
    // A panel switch: 1 when the new panel's dock icon is right of the old one's
    property int motionDir: 0

    // The dock's icons by section (off or undocked states and empty sections
    // dropped), and in one row: the order panel switches step and slide in
    readonly property var dockSections: Views.dockSections(Settings.values.dock.sections).map(s => s.items.filter(m => root.enabled(m) && root.docked(m))).filter(items => items.length > 0)
    readonly property var dockOrder: dockSections.reduce((all, items) => all.concat(items), [])

    property bool pinned: false
    readonly property bool hoverOpened: expanded && mode !== "peek" && !pinned

    property string peekKind: ""
    property var peekData: ({})
    // Same-width peeks swap their content in place; others morph the shape
    readonly property var levelPeeks: PeekKinds.all.filter(p => p.shape === "level").map(p => p.kind)
    readonly property var widePeeks: PeekKinds.all.filter(p => p.shape === "wide").map(p => p.kind)
    // Which of IslandBody's two peek views shows the peek (0 or 1)
    property int peekSlot: 0
    // ms the current peek shows; 0 = until clicked or dismissed
    property int peekDuration: 0
    readonly property int peekMinRemaining: 1000

    // A peek ended: reason "timeout", "clicked", "dismissed", "replaced" or
    // "opened" (a state opened over it); `remaining`: what its timer had left
    // (0 without a time). Sent before the mode changes, from endPeek() only.
    signal peekEnded(kind: string, data: var, reason: string, remaining: int)

    // The pointer is on the island: a peek under it waits
    property bool peekHeld: false

    // How many items the bar's folding part (the tray) draws; its list shows the
    // rest. 0 while no zone holds it: the list shows them all.
    property int barFoldCount: 0

    // The island's menu (MenuLayer): what openMenu() got, or null
    property var menuSpec: null
    // While it shows the island stays open, has the keyboard and the click
    // catcher maps
    readonly property bool menuShown: menuSpec !== null
    // The menu on the output (Island sets it), for the mask and the catcher
    property rect menuRect: Qt.rect(0, 0, 0, 0)

    // The state a click on a peek opens, by kind (PeekSpec.opens); "": none
    readonly property var peekTargets: PeekKinds.all.reduce((targets, p) => {
        targets[p.kind] = p.opens;
        return targets;
    }, {})
    // Set only during openPeekTarget(): { section, data } for SharedPanelView
    property var opening: null

    property string output: ""
    // The island's hit area on its output (Island sets it), for the idle dim
    property rect hitRect: Qt.rect(0, 0, 0, 0)
    readonly property bool fullscreenWindow: output !== "" && Compositor.fullscreenOn(output)
    readonly property bool fullscreen: Settings.values.island.fullscreen.hide && fullscreenWindow
    // Hidden by the user (IPC `island hide|show|toggleHidden`) on every output
    property bool userHidden: false
    // At rest over that window, or hidden by the user: the notch is hidden and
    // takes no input; peeks and opened views still show
    readonly property bool hidden: (fullscreen || userHidden) && mode === "rest"

    // Rest, peek and the bar always; a view while its enable key is on (none:
    // always); a shared panel while any of its modules is on
    function enabled(m: string): bool {
        if (Views.fixed.includes(m))
            return true;
        const view = Views.byId(m);
        if (view === null)
            return false;
        if (view.shared === true)
            return view.enableAny.some(k => Settings.isOn(k));
        return view.enable === "" || Settings.isOn(view.enable);
    }

    // The island's IslandBody, on the main output (panels, lendsKeyboard). Qt
    // nulls it when that island goes; a newer one sets itself on completion.
    property IslandBody body: null

    // A state's dock icon shows unless its view says otherwise (PanelView.docked)
    function docked(m: string): bool {
        return body?.panels[m]?.docked ?? true;
    }

    // The setting that turns a state on, for warnings
    function switchOf(m: string): string {
        const view = Views.byId(m);
        return view?.shared === true ? view.enableAny.join(", ") : view?.enable ?? "";
    }

    // Opens the island's menu (MenuLayer). `spec`: { anchorItem, entries
    // (Menu's), current, onPick(entry), source (optional childrenOf/trigger),
    // align ("end": end on end) }. One menu at a time; it closes on a pick, Esc,
    // a click elsewhere, closeMenu() or a change of state.
    function openMenu(spec: var): void {
        if (!(spec?.anchorItem ?? null)) {
            console.warn("island: openMenu needs an anchorItem");
            return;
        }
        menuSpec = spec;
    }

    function closeMenu(): void {
        if (!menuShown)
            return;
        menuSpec = null;
    }

    // The island's menu shows at `item` (its anchorItem)
    function menuAt(item: Item): bool {
        return menuSpec !== null && menuSpec.anchorItem === item;
    }

    function open(m: string, byHover: bool): void {
        if (m === "peek") {
            console.warn("island: peek opens on events only, not by open()");
            return;
        }
        if (!modes.includes(m)) {
            console.warn("island: unknown mode", m);
            return;
        }
        if (!enabled(m)) {
            console.warn(`island: ${m} is off (${switchOf(m)})`);
            return;
        }
        if (m === "rest") {
            close();
            return;
        }
        endPeek("opened");
        go(m, false);
        pinned = !(byHover ?? false);
    }

    function close(): void {
        closeWith("dismissed");
    }

    function closeWith(reason: string): void {
        closeSerial++;
        endPeek(reason);
        go("rest", false);
        pinned = false;
    }

    // Counts closes: a press that began before a close (Escape while held) is
    // dropped, so the island doesn't reopen on release
    property int closeSerial: 0

    function rank(m: string): int {
        return m === "rest" ? 0 : m === "peek" ? 1 : m === "bar" ? 2 : 3;
    }

    // The one place the mode changes: motion and direction first, then the mode
    function go(m: string, swap: bool): void {
        const from = mode;
        if (m === from && m !== "peek")
            return;
        // A menu belongs to the state it opened in
        closeMenu();
        const r = rank(m);
        const r0 = rank(from);
        motion = swap ? "swap" : r === 3 && r0 === 3 ? "switch" : r < r0 ? "close" : m === "peek" ? "peek" : "open";
        const a = dockOrder.indexOf(from);
        const b = dockOrder.indexOf(m);
        motionDir = motion === "switch" && a >= 0 && b >= 0 ? Math.sign(b - a) : 0;
        decay.interval = Theme.morph(motion);
        decay.restart();
        mode = m;
    }

    function endPeek(reason: string): void {
        if (mode !== "peek")
            return;
        const left = peekLeft();
        peekTimer.stop();
        peekEnded(peekKind, peekData, reason, left);
    }

    function peekLeft(): int {
        if (peekDuration <= 0)
            return 0;
        if (!peekTimer.running)
            return peekDuration;
        const interval = peekTimer.interval;
        return Math.max(Math.min(peekMinRemaining, interval), interval - peekClock.elapsedMs());
    }

    // Pins the bar open, or closes whatever is pinned
    function toggle(): void {
        if (pinned)
            close();
        else
            open("bar", false);
    }

    function togglePanel(m: string): void {
        open(mode === m ? "bar" : m, false);
    }

    // From a panel, the next (1) or previous (-1) one in the dock's order; `wrap`
    // goes round (Ctrl+Tab), else the ends stay (the dock's scroll)
    function stepPanel(delta: int, wrap: bool): void {
        const n = dockOrder.length;
        if (rank(mode) < 3 || n === 0)
            return;
        const i = dockOrder.indexOf(mode);
        const j = i < 0 ? (delta > 0 ? 0 : n - 1) : wrap ? (i + delta + n) % n : Math.max(0, Math.min(n - 1, i + delta));
        if (dockOrder[j] !== mode)
            open(dockOrder[j], false);
    }

    // Only over the rest notch or another peek. `duration` ms, 0 = until clicked
    // or dismissed; `first` > 0: the first run is that long (a peek coming back
    // with what it had left). A repeat level key updates in place; anything else
    // goes to the other peek view.
    function peek(kind: string, data: var, duration: int, first: int): void {
        if (mode !== "rest" && mode !== "peek")
            return;
        if (!(kind in peekTargets)) {
            console.warn("island: unknown peek kind", kind);
            return;
        }
        endPeek("replaced");
        const from = mode === "peek" ? peekKind : "";
        const inPlace = from === kind && levelPeeks.includes(kind);
        const swap = from !== "" && !inPlace && widePeeks.includes(from) === widePeeks.includes(kind);
        go("peek", swap);
        if (from !== "" && !inPlace)
            peekSlot = 1 - peekSlot;
        peekKind = kind;
        peekData = data;
        peekDuration = Math.max(0, duration ?? 0);
        pinned = false;
        runPeekTimer(first > 0 ? first : peekDuration);
    }

    // New data for a showing peek of `kind` (the idle countdown): no motion
    function updatePeek(kind: string, data: var): void {
        if (mode !== "peek" || peekKind !== kind)
            return;
        peekData = data;
        restartPeek();
    }

    function restartPeek(): void {
        if (mode === "peek")
            runPeekTimer(peekDuration);
    }

    function runPeekTimer(ms: int): void {
        peekTimer.stop();
        if (!peekHeld && peekDuration > 0) {
            peekTimer.interval = ms;
            peekClock.restart();
            peekTimer.start();
        }
    }

    // The pointer holds the peek; leaving gives it its full time again
    function holdPeek(held: bool): void {
        peekHeld = held;
        if (mode !== "peek")
            return;
        if (held)
            peekTimer.stop();
        else
            restartPeek();
    }

    // A click on the peek: opens `target`, or its PeekSpec's state, pinned. Not
    // through open(): its "opened" would requeue a clicked notification. A
    // target that is off falls back to the peek's own state, else the peek ends.
    function openPeekTarget(target: string): void {
        if (mode !== "peek")
            return;
        const own = peekTargets[peekKind];
        let m = target || own;
        if (m !== "" && (!modes.includes(m) || m === "rest" || m === "peek" || !enabled(m))) {
            const fallback = enabled(own) ? own : "";
            if (m !== own) {
                const off = modes.includes(m) && !enabled(m) ? `, it is off (${switchOf(m)})` : "";
                console.warn(`island: a peek click can't open ${m}${off} - ${fallback !== "" ? "opening " + fallback : "closing"}`);
            }
            m = fallback;
        }
        if (m === "") {
            closeWith("clicked");
            return;
        }
        const from = m === own ? {
            section: PeekKinds.byKind(peekKind)?.section ?? "",
            data: peekData
        } : null;
        endPeek("clicked");
        opening = from;
        go(m, false);
        opening = null;
        pinned = true;
    }

    // Warns about a core kind's target that is no view (a module's may name a
    // panel the build left out: its click just ends the peek)
    function checkPeekTargets(): void {
        const core = Array.from(PeekKinds.core).map(p => p.kind);
        for (const kind of Object.keys(peekTargets)) {
            if (PeekKinds.byKind(kind) !== null && !core.includes(kind))
                continue;
            if (peekTargets[kind] !== "" && !Views.ids.includes(peekTargets[kind]))
                console.warn(`island: the ${kind} peek opens ${peekTargets[kind]}, which is no view in shell/registry/Views.qml`);
        }
    }

    Component.onCompleted: Qt.callLater(checkPeekTargets)

    Connections {
        target: Settings

        function onValuesChanged(): void {
            if (!root.enabled(root.mode))
                root.close();
        }
    }

    Timer {
        id: decay

        onTriggered: root.motion = "resize"
    }

    // Since peekTimer last started
    ElapsedTimer {
        id: peekClock
    }

    Timer {
        id: peekTimer

        onTriggered: if (root.mode === "peek")
            root.closeWith("timeout")
    }
}

import QtQuick
import Quickshell
import Quickshell.Io

import qs.island
import qs.ui.patterns

// IPC "lookprobe": the shared panel look as the island has it
Scope {
    IpcHandler {
        target: "lookprobe"

        // Shown sections and Dividers top to bottom ("|" a Divider or the header's line; objectName, "*" the
        // lead, "^" a header part); "none" without the panel. Read from header and body, not visibility (a
        // closed panel is invisible as a whole); the body's spacing rule, never drawn, has no width.
        function layout(): string {
            const view = IslandState.body?.panels["look"] ?? null;
            if (view === null)
                return "none";
            const found = [];
            const walk = item => {
                for (const c of item?.children ?? []) {
                    if (c instanceof Divider && c.width > 0 || view.shown.includes(c))
                        found.push({
                            c: c,
                            y: c.mapToItem(view, 0, 0).y
                        });
                    else if (!(c instanceof PanelSection))
                        walk(c);
                }
            };
            walk(view.header);
            if (view.header !== null && view.header.implicitHeight > 0)
                found.push({
                    c: null,
                    y: view.header.mapToItem(view, 0, view.header.implicitHeight - 1).y
                });
            walk(view.bodyScroll);
            found.sort((a, b) => a.y - b.y);
            return found.map(f => f.c === null || f.c instanceof Divider ? "|" : f.c.objectName + (f.c.lead ? "*" : "") + (Array.from(view.header.parts).includes(f.c) ? "^" : "")).join(" ");
        }

        // Body scrolled to its end and back: "atMax=<b> scrolls=<b> lead=<stays|moves> last=<stays|moves>";
        // "none" without the panel
        function scroll(): string {
            const view = IslandState.body?.panels["look"] ?? null;
            if (view === null || view.shown.length === 0)
                return "none";
            const lead = view.shown[0];
            const last = view.shown[view.shown.length - 1];
            const at = s => Math.round(s.mapToItem(view, 0, 0).y);
            const before = [at(lead), at(last)];
            const flick = view.bodyScroll.flick;
            flick.contentY = flick.originY + Math.max(0, flick.contentHeight - flick.height);
            const after = [at(lead), at(last)];
            flick.contentY = flick.originY;
            const word = (a, b) => a === b ? "stays" : "moves";
            return `atMax=${view.atMax} scrolls=${view.bodyScroll.scrolls} lead=${word(before[0], after[0])} last=${word(before[1], after[1])}`;
        }

        // Each section by name, present or not: "<name>:active=<b>,opened=<n>,closed=<n>"
        function sections(): string {
            const view = IslandState.body?.panels["look"] ?? null;
            if (view === null)
                return "none";
            return view.all.map(s => `${s.objectName}:active=${s.panelActive},opened=${s.opens},closed=${s.closes}`).sort().join(" ");
        }
    }
}

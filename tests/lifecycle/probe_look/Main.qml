import QtQuick
import Quickshell
import Quickshell.Io

import qs.island
import qs.patterns

// IPC "lookprobe": the shared panel look as the island has it
Scope {
    IpcHandler {
        target: "lookprobe"

        // Its shown sections and Dividers, top to bottom, "|" for a
        // Divider: a section's objectName, "*" when it is the lead, "^" when
        // it sits in the header area; "none" without the panel. Read from
        // the panel's header and body, not by visibility (a closed panel is
        // invisible as a whole).
        function layout(): string {
            const view = IslandState.body?.panels["look"] ?? null;
            if (view === null)
                return "none";
            const found = [];
            const walk = item => {
                for (const c of item?.children ?? []) {
                    if (c instanceof Divider || view.shown.includes(c))
                        found.push({
                            c: c,
                            y: c.mapToItem(view, 0, 0).y
                        });
                    else if (!(c instanceof PanelSection))
                        walk(c);
                }
            };
            walk(view.header);
            walk(view.bodyArea.parent);
            found.sort((a, b) => a.y - b.y);
            return found.map(f => f.c instanceof Divider ? "|" : f.c.objectName + (f.c.lead ? "*" : "") + (f.c.parent === view.headArea ? "^" : "")).join(" ");
        }

        // The body scrolled to its end and back: "atMax=<b> scrolls=<b>
        // lead=<stays|moves> last=<stays|moves>", the lead's and the last
        // section's place in the panel before and at the end; "none"
        // without the panel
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

        // Each section (present or not): "<name>:active=<b>,opened=<n>,closed=<n>",
        // by name
        function sections(): string {
            const view = IslandState.body?.panels["look"] ?? null;
            if (view === null)
                return "none";
            return view.all.map(s => `${s.objectName}:active=${s.panelActive},opened=${s.opens},closed=${s.closes}`).sort().join(" ");
        }
    }
}

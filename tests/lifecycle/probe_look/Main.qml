import QtQuick
import Quickshell
import Quickshell.Io

import qs.island

// IPC "lookprobe": the shared panel look as the island has it
Scope {
    IpcHandler {
        target: "lookprobe"

        // Its shown sections and Dividers, top to bottom, "|" for a
        // Divider: a section's objectName, "*" when it is the lead, "^" when
        // it sits in the header area; "none" without the panel. Read from
        // the panel's areas, not by visibility (a closed panel is invisible
        // as a whole).
        function layout(): string {
            const view = IslandState.body?.panels["look"] ?? null;
            if (view === null)
                return "none";
            const found = [];
            const walk = item => {
                for (const c of item.children) {
                    if (c.piece === "Divider" || view.shown.includes(c))
                        found.push({
                            c: c,
                            y: c.mapToItem(view, 0, 0).y
                        });
                    else if (c.piece !== "PanelSection")
                        walk(c);
                }
            };
            walk(view.headArea);
            walk(view.bodyArea.parent);
            found.sort((a, b) => a.y - b.y);
            return found.map(f => f.c.piece === "Divider" ? "|" : f.c.objectName + (f.c.lead ? "*" : "") + (f.c.parent === view.headArea ? "^" : "")).join(" ");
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

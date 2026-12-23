.pragma library

// A panel list's height (ListBox, a growable ScrollBox) in `room`: all of `content` while it fits, else whole
// rows (`rowHeight`, `gap`) and half the next, so the cut runs through a row's middle; never under two and a
// half rows (all of `content` when shorter).
function of(content, room, rowHeight, gap) {
    const step = rowHeight + gap;
    const floor = Math.min(content, 2 * step + rowHeight / 2);
    const h = content <= room + 0.5 ? content : Math.max(0, Math.floor((room - rowHeight / 2) / step)) * step + rowHeight / 2;
    return Math.max(floor, h);
}

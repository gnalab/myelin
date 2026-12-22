// The height of a panel's list (ListBox, a growable ScrollBox) in the room its PanelView gives it.
.pragma library

// All of `content` while it fits `room`, else whole rows (`rowHeight`, `gap` between them) and half of the
// next, so the cut runs through a row's middle; never under the floor: two rows and a half (all of
// `content` when shorter). `rowHeight` 0 (rows of no one height): no cut to rows, the floor 2.5 `tall`.
function of(content, room, rowHeight, gap, tall) {
    if (rowHeight <= 0)
        return Math.max(Math.min(content, 2.5 * tall), Math.min(content, room));
    const step = rowHeight + gap;
    const floor = Math.min(content, 2 * step + rowHeight / 2);
    const h = content <= room + 0.5 ? content : Math.max(0, Math.floor((room - rowHeight / 2) / step)) * step + rowHeight / 2;
    return Math.max(floor, h);
}

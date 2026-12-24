.pragma library

// A panel list's height (ListBox) in `room`: content while it fits; past the room all of the room; never
// under two and a half rows (all of content when shorter)
function of(content, room, rowHeight, gap) {
    const floor = Math.min(content, 2 * (rowHeight + gap) + rowHeight / 2);
    return Math.max(floor, content <= room + 0.5 ? content : room);
}

// of() for items of their own heights (a list of Boxes): never under its first two items and half the third
// (`heights`, top down; all of content when shorter)
function ofItems(content, room, heights, gap) {
    let least = 0;
    for (let i = 0; i < Math.min(3, heights.length); i++)
        least += (i > 0 ? gap : 0) + (i < 2 ? heights[i] : heights[i] / 2);
    const floor = Math.min(content, least);
    return Math.max(floor, content <= room + 0.5 ? content : room);
}

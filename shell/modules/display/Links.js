.pragma library

// Linked displays, for Brightness and the gallery's Brightness alike: a
// linked display has `linkLevel` (its level when it joined, less the
// group's shift at that time; NaN or unset while it hasn't joined, since a
// level less the shift can be below 0) and the linked group one shift: a
// linked display stands at linkLevel + shift, so moving one moves every
// linked display by as much, each keeping its own value.

// `d` to `level` through `svc` (Brightness, or the gallery's: its displays,
// linkShift and setLevel): an unlinked display alone; a linked one moves
// every linked display (move()), `low` being d's floor (a level)
function lead(svc, d, level, low) {
    if (!svc.displays.includes(d) || !d.linked) {
        svc.setLevel(d, level);
        return;
    }
    const linked = svc.displays.filter(o => o.linked);
    const moved = move(linked, d, level, low, svc.linkShift);
    svc.linkShift = moved.shift;
    linked.forEach((o, i) => svc.setLevel(o, moved.levels[i]));
}

// `d` (one of `linked`) moved to `level`, its own range low..1: the group's
// new shift and the level of each display of `linked`, in its order. A
// display that hasn't joined yet joins at its level; `d` held outside its
// range (at an end while others moved) starts from where it is, its offset
// gone, so the others don't jump by what it was held back. A display at an
// end stops there while the others move on (each display's own range
// clamps its level), and gets its offset back on the way back.
function move(linked, d, level, low, shift) {
    for (const o of linked) {
        if (!Number.isFinite(o.linkLevel))
            o.linkLevel = o.level - shift;
    }
    const here = d.linkLevel + shift;
    if (here < low || here > 1)
        d.linkLevel = Math.max(low, Math.min(1, here)) - shift;
    const next = Math.max(low, Math.min(1, level)) - d.linkLevel;
    return {
        shift: next,
        levels: linked.map(o => o.linkLevel + next)
    };
}

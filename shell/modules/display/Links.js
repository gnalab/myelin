.pragma library

// Linked displays, for Brightness and its gallery fixture: a linked display stands at linkLevel + the
// group's shift (linkLevel: its level on joining less the shift then; NaN before it joins, as it can
// be below 0), so moving one moves every linked display by as much.

// Through `svc` (Brightness or the gallery's: displays, linkShift, setLevel): an unlinked display alone;
// a linked one moves every linked display (move()); `low` is d's floor (a level)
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

// `d` (one of `linked`, range low..1) moved to `level`: the group's new shift and each linked display's
// level, in order. A display not joined yet joins at its level. `d` held at an end starts from where it
// is, its offset gone, so the others don't jump. Another display at an end stops there (clamped) and
// gets its offset back on the way back.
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

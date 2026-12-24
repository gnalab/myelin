.pragma library

// The nearest item above `item` (its parent first) for which `test(item)` holds, null when none does. Read in a
// binding it follows the parents: re-parenting the item or any item above it reads it again.
function nearest(item, test) {
    for (let p = item ? item.parent : null; p; p = p.parent) {
        if (test(p))
            return p;
    }
    return null;
}

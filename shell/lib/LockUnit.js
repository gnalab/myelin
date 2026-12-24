.pragma library
.import "Ancestor.js" as Ancestor

// The lock's unit L in px for `item`: the `lockUnit` of the nearest item above it that has one (LockContent: its
// screen's height / 84 x lock.scale); 0 outside a lock surface. Read in a binding it follows the parents:
// re-parenting the item or any item above it reads it again.
function of(item) {
    const p = Ancestor.nearest(item, a => typeof a.lockUnit === "number");
    return p ? p.lockUnit : 0;
}

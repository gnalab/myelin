.pragma library
.import "Ancestor.js" as Ancestor

// Where a control or a piece stands, read from the nearest item above it whose `place` names one: "form" (a
// Form, a FormActions), "line" (a header's part, a panel body's line), "row" (a row and its end slots, a line
// of buttons, an IconButton's confirm button), "dock" (the dock). "row" when none does (a peek's slot). Read in a binding it
// follows the parents: re-parenting the control or any item above it reads it again.
function of(item) {
    const p = Ancestor.nearest(item, a => typeof a.place === "string" && a.place !== "");
    return p ? p.place : "row";
}

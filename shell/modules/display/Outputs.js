.pragma library

// A display ({ label, output }) and its output, for Brightness, the Display section and the gallery

// On `output` (a known one)
function onOutput(d, output) {
    return output !== "" && d.output === output;
}

// Else the first; null for an empty list
function onOutputOrFirst(list, output) {
    return list.find(d => onOutput(d, output)) ?? list[0] ?? null;
}

// Its label, plus its output between `before` and `after` when known and not the label itself
// ("Built-in · eDP-1", "Built-in (eDP-1)")
function nameOf(d, before, after) {
    return d.output !== "" && d.output !== d.label ? d.label + before + d.output + after : d.label;
}

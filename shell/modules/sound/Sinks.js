.pragma library

// Rules Audio, the sound view and the gallery's Audio share. An output is
// a PipeWire sink: Audio's nodes, or the gallery's Audio's plain objects of
// the same shape (name, description, nickname, properties). Its properties
// are there only while the node is bound (Audio binds the default one
// always, the others while the sound view is open).

// The highest volume set from the shell, as a level, from sound.max (100 to
// 150 percent); above 1 boosts
function highest(max) {
    return max / 100;
}

// A slider's or a volume key's step, as a level, from sound.step (percent)
function step(percent) {
    return percent / 100;
}

// The microphone shows on the sound panel: sound.mic (`on`), while an app
// records (`recording`)
function micShown(on, recording) {
    return on === true && recording;
}

// Its name for a list
function name(node) {
    return node.description || node.nickname || node.name;
}

// The outputs to list: all but those `hide` (sound.hide) names by node name
// or list name, in any case; `current` (the one in use) always
function shown(nodes, hide, current) {
    const names = hide.map(i => String(i).toLowerCase());
    return nodes.filter(n => n === current || !names.includes((n.name ?? "").toLowerCase()) && !names.includes(name(n).toLowerCase()));
}

// What it is, for its icon: "headphones" (headphones or a headset, by its
// form factor or its icon name), "display" (a TV, or HDMI or DisplayPort:
// a monitor's speakers), else "speaker"
function kind(node) {
    const p = node.properties ?? {};
    const form = p["device.form-factor"] ?? "";
    const icon = p["device.icon-name"] ?? p["device.icon_name"] ?? "";
    if (["headphone", "headset", "hands-free", "handset"].includes(form) || /headphone|headset/.test(icon))
        return "headphones";
    if (form === "tv" || /hdmi|displayport/i.test(`${node.name} ${p["device.profile.name"] ?? ""}`))
        return "display";
    return "speaker";
}

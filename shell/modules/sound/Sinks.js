.pragma library
.import "../../lib/Hide.js" as Hide

// Output and app rules for Audio, the sound view and the gallery fixture. An output is a PipeWire sink
// node or a plain object of its shape (properties only while bound); an app's streams likewise.

// sound.max percent (100 to 150) -> level; above 1 boosts
function highest(max) {
    return max / 100;
}

// sound.step percent -> level
function step(percent) {
    return percent / 100;
}

function micShown(on, recording) {
    return on === true && recording;
}

function name(node) {
    return node.description || node.nickname || node.name;
}

// All but those `hide` (sound.hide) names by node or list name, any case; `current` always
function shown(nodes, hide, current) {
    return nodes.filter(n => n === current || !Hide.named(hide, [n.name, name(n)]));
}

// "headphones" (by form factor or icon name), "display" (TV, HDMI or DisplayPort), else "speaker"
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

function appVolume(streams) {
    return streams.reduce((v, n) => Math.max(v, n.audio.volume), 0);
}

function appMuted(streams) {
    return streams.length > 0 && streams.every(n => n.audio.muted);
}

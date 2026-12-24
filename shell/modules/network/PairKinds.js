.pragma library

// Bluetooth pairing request kinds (Bluez.requestKind) by how they are answered, and what the peek and
// the network view show of a request (code, service).

// A code to type here: opens the network view (typing needs the keyboard); every other kind (a code to
// confirm, a device pairing from its side, a service, a code shown) is answered on the peek
var entry = ["passkey", "pin"];
// A code shown to type on the device: nothing to answer but Cancel
var display = ["displayPasskey", "displayPin"];

// The answers to a request of `kind`, in the network view's form and on the peek: the first button ("Cancel"
// for a code typed here or shown, which stops the pairing, else "Reject"); the primary one ("Pair" for a code
// typed here or to confirm, "Allow" for a device pairing from its side or asking for a service), none for a
// code shown
function rejectLabel(kind) {
    return entry.includes(kind) || display.includes(kind) ? "Cancel" : "Reject";
}

function acceptLabel(kind) {
    return display.includes(kind) ? "" : entry.includes(kind) || kind === "confirm" ? "Pair" : "Allow";
}

// Styled text, a passkey (6 digits) spaced in threes ("482 913"); the first `lit` digits in `litColor`.
// `escaped` is Markup.escaped (a library script can't reach qs.lib).
function code(text, lit, litColor, escaped) {
    const chars = Array.from(text).map(c => escaped(c));
    const spaced = part => part.map((c, i) => (i > 0 && i % 3 === 0 && chars.length === 6 ? " " : "") + c).join("");
    const all = spaced(chars);
    if (lit <= 0)
        return all;
    const cut = spaced(chars.slice(0, lit)).length;
    return `<font color="${litColor}">${all.slice(0, cut)}</font>${all.slice(cut)}`;
}

// Common profiles of a service request, by 16-bit id in the Bluetooth base UUID (BlueZ lib/bluetooth/uuid.h)
var services = {
    "110a": "Audio",
    "110b": "Audio",
    "110d": "Audio",
    "110c": "Media controls",
    "110e": "Media controls",
    "1108": "Calls",
    "1112": "Calls",
    "111e": "Calls",
    "111f": "Calls",
    "1124": "Input",
    "1812": "Input",
    "1115": "Network",
    "1116": "Network",
    "1117": "Network",
    "112e": "Contacts",
    "112f": "Contacts",
    "1130": "Contacts",
    "1132": "Messages",
    "1133": "Messages",
    "1134": "Messages",
    "1105": "File transfer",
    "1106": "File transfer"
};

// "" for one not in the list
function serviceName(uuid) {
    const m = /^0000([0-9a-f]{4})-0000-1000-8000-00805f9b34fb$/i.exec(uuid);
    return m ? services[m[1].toLowerCase()] ?? "" : "";
}

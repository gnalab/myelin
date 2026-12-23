.pragma library

// Join form rules shared by Network.qml and its gallery fixture: WPA key length, fields a join still
// needs, inner authentication per EAP method, and when a network is busy.

// Phase 2 per EAP method, as NetworkManager names them: PEAP carries EAP methods, TTLS the plain ones
var phase2Methods = {
    peap: ["mschapv2", "gtc"],
    ttls: ["pap", "mschapv2", "mschap", "chap"]
};

// UTF-8 bytes (an SSID and a WPA key are counted in bytes)
function byteLength(text) {
    return encodeURIComponent(text).replace(/%[0-9A-F]{2}/g, "x").length;
}

// What is wrong with a WPA key so far; "" when it would do or is empty: 8 to 63 bytes, or 64 hex digits
function pskHint(key) {
    const bytes = byteLength(key);
    if (bytes === 0 || bytes >= 8 && bytes <= 63 || /^[0-9a-fA-F]{64}$/.test(key))
        return "";
    return bytes < 8 ? "At least 8 characters" : "At most 63 characters";
}

// A needed field is empty (Join waits): the SSID, a WPA key, for 802.1X username, password and CA file
function joinMissing(o) {
    return o.ssid === "" || o.security === "psk" && o.password === "" || o.security === "eap" && (o.identity === "" || o.password === "" || o.ca === "file" && o.caPath === "");
}

// Busy (Cancel ends it), from flags { joining (a join of it runs), attempted (the attempt is on it),
// connecting (NetworkManager connecting it) }
function busy(s) {
    return s.joining || s.attempted || s.connecting;
}

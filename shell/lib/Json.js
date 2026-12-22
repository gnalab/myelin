// JSON text read without exceptions.
.pragma library

// The value `text` holds as JSON; null when it holds none (not JSON, empty) or holds null
function parse(text) {
    try {
        return JSON.parse(text);
    } catch (e) {
        return null;
    }
}

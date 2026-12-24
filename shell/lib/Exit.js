// What the exit code of a command run as ["timeout", N, tool, ...] through Job says
.pragma library

// "ok" (0), "missing" (-1: timeout didn't start; 126/127: the tool isn't there or can't run), "timeout"
// (124), "failed" (anything else)
function kind(code) {
    if (code === 0)
        return "ok";
    if (code === -1 || code === 126 || code === 127)
        return "missing";
    return code === 124 ? "timeout" : "failed";
}

// The line for a failed run: notFound's text when the tool is missing (timeout's for code -1), "Timed out"
// (124), else "<label> failed (exit <code>)", exit 0 included
function failText(code, tool, label) {
    const k = kind(code);
    if (k === "missing")
        return notFound(code === -1 ? "timeout" : tool, "").text;
    return k === "timeout" ? "Timed out" : `${label} failed (exit ${code})`;
}

// A missing command as ui/patterns/Missing shows it: { cmd, text: "<cmd> not found", reason: what it costs }
function notFound(cmd, reason) {
    return {
        cmd: cmd,
        text: `${cmd} not found`,
        reason: reason
    };
}

// What the exit code of a command run as ["timeout", N, tool, ...] through Job says.
.pragma library

// "ok" (0), "missing" (-1: timeout itself didn't start; 126/127: the tool
// isn't there or can't run), "timeout" (124: timeout stopped it), "failed"
// (anything else)
function kind(code) {
    if (code === 0)
        return "ok";
    if (code === -1 || code === 126 || code === 127)
        return "missing";
    return code === 124 ? "timeout" : "failed";
}

// The line for a missing command: timeout's when it didn't start, else `tool`'s
function missingText(code, tool) {
    return `Command not found: ${code === -1 ? "timeout" : tool}`;
}

// The line for a failed run: missingText when the tool is missing, "Timed out" (124), else
// "<label> failed (exit <code>)", exit 0 included
function failText(code, tool, label) {
    const k = kind(code);
    if (k === "missing")
        return missingText(code, tool);
    return k === "timeout" ? "Timed out" : `${label} failed (exit ${code})`;
}

// The command a missingText line names, else "" (another line)
function missingCmd(note) {
    const m = /^Command not found: (.+)$/.exec(note);
    return m ? m[1] : "";
}

// A missing command as patterns/Missing shows it: { cmd, text: "<cmd> not found", reason: what it costs }.
// Tools.missing and every feature that finds a missing command itself use it.
function notFound(cmd, reason) {
    return {
        cmd: cmd,
        text: `${cmd} not found`,
        reason: reason
    };
}

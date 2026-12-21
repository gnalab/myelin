// What the exit code of a command run as ["timeout", N, tool, ...] through
// Job (lib/Job.qml) says, for every caller that runs one that way.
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

// The line for a missing command: timeout's when it didn't start, else
// `tool`'s
function missingText(code, tool) {
    return `Command not found: ${code === -1 ? "timeout" : tool}`;
}

// The command a missingText line names, else "" (another line)
function missingCmd(note) {
    const m = /^Command not found: (.+)$/.exec(note);
    return m ? m[1] : "";
}

// A missing command as patterns/Missing shows it: { cmd, text: "<cmd> not
// found", reason: what it costs }. The one place of these words: Tools.missing
// and every feature that learns of a missing command on its own use it.
function notFound(cmd, reason) {
    return {
        cmd: cmd,
        text: `${cmd} not found`,
        reason: reason
    };
}

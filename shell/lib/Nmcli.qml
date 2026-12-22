pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

// nmcli's formats, for the features that run it (with LC_ALL=C, so its messages are fixed English).
// Imports only QtQuick, QtQml and Quickshell: every layer may use it.
Singleton {
    // A value for nmcli's passwd-file, which unescapes backslashes and 3-digit octal and strips unescaped
    // whitespace at either end
    function passwdValue(value: string): string {
        const octal = {
            " ": "\\040",
            "\t": "\\011",
            "\n": "\\012",
            "\v": "\\013",
            "\f": "\\014",
            "\r": "\\015"
        };
        return value.replace(/\\/g, "\\\\").replace(/[ \t\n\v\f\r]/g, c => octal[c]);
    }

    // One line of `nmcli -t` output split on ":"; a colon in a value comes as "\:", a backslash as "\\"
    function fields(line: string): var {
        const out = [];
        let field = "";
        for (let i = 0; i < line.length; i++) {
            const c = line[i];
            if (c === "\\" && i + 1 < line.length) {
                field += line[++i];
            } else if (c === ":") {
                out.push(field);
                field = "";
            } else {
                field += c;
            }
        }
        out.push(field);
        return out;
    }

    // nmcli's error line ("Error: ..."), else its first line
    function errorLine(errors: string): string {
        const lines = errors.split("\n").map(l => l.trim()).filter(l => l !== "");
        const line = lines.find(l => l.startsWith("Error:")) ?? lines[0] ?? "";
        return line.replace(/^Error: */, "");
    }

    // What any changing nmcli call can fail with: polkit refused it, or NetworkManager isn't running
    // (exit 8); "" otherwise
    function commonError(code: int, errors: string): string {
        if (/Insufficient privileges|Not authorized/.test(errors))
            return "Not allowed (polkit)";
        if (code === 8)
            return "NetworkManager isn't running";
        return "";
    }
}

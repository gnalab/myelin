pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Quickshell

import "Entities.js" as Entities

// Markup (the little HTML of notification bodies and tray tooltips) as plain text, and plain text made
// safe for a StyledText label.
// Imports only QtQuick, QtQml and Quickshell: every layer may use it.
Singleton {
    id: root

    // The entities decode() knows by name (HTML 4's and &apos;); &nbsp; becomes a plain space
    readonly property var named: Entities.named

    // `text` with named (&eacute;, &copy;) and numeric (&#39;, &#x27;) entities decoded; a name not in
    // the table as written counts in lower case (&AMP;, &NBSP;); others and code points out of Unicode's
    // range stay as written
    function decode(text: string): string {
        return text.replace(/&(#x[0-9a-f]+|#[0-9]+|[a-z][a-z0-9]*);/gi, (m, c) => {
            if (c[0] !== "#") {
                const name = Object.prototype.hasOwnProperty.call(root.named, c) ? c : c.toLowerCase();
                return Object.prototype.hasOwnProperty.call(root.named, name) ? root.named[name] : m;
            }
            const code = c[1] === "x" || c[1] === "X" ? parseInt(c.substring(2), 16) : parseInt(c.substring(1), 10);
            return code > 0 && code <= 0x10ffff ? String.fromCodePoint(code) : m;
        });
    }

    // Markup as one line of plain text: tags out, entities decoded, white space runs as one space
    function plain(markup: string): string {
        return decode(markup.replace(/<[^>]*>/g, "")).replace(/\s+/g, " ").trim();
    }

    // Markup's first line with text, as plain text (<br>, </p> and </div> end a line); "" for none
    function firstLine(markup: string): string {
        const text = decode(markup.replace(/<br\s*\/?>|<\/p>|<\/div>/gi, "\n").replace(/<[^>]*>/g, ""));
        return text.split("\n").map(line => line.trim()).find(line => line !== "") ?? "";
    }

    // Plain text for a StyledText label: &, < and > escaped, so it never reads as markup
    function escaped(text: string): string {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }
}

.pragma library

// The calculator's text rules, for Calculator and its gallery fixture

// A calculation in the app search ("auto"): only digits, spaces, . + - * / ^ % and parentheses, with a
// digit and an operator after the leading sign (a plain number is none). A regex, so ordinary text
// starts no qalc (qalc reads plain words as units and would answer them).
function looksLikeMath(text) {
    const s = String(text).trim();
    return /^[0-9.\s+\-*\/^%()]+$/.test(s) && /[0-9]/.test(s) && /[-+*\/^%]/.test(s.replace(/^[-+]/, ""));
}

// May go to qalc. qalc can run commands and read or write files (command(), load(), export(), plot())
// and reads escapes and quotes: text with those names (any case, anywhere: "2export(" is a call too) or
// with a quote or backslash never goes to it.
function safeForQalc(text) {
    const s = String(text);
    return s.trim() !== "" && !/["'\\]/.test(s) && !/(command|export|load|plot)/i.test(s);
}

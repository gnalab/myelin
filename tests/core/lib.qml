//@ pragma StateDir $BASE/myelin
import QtQuick
import Quickshell

import qs.lib
import qs.testlib

import "cases.js" as Cases
import "expected.js" as Expected

// lib/ (Format, Markup, Log) against the outputs of the functions it took
// over (expected.js) over cases.js. Where the one entity table changes an
// output on purpose, the change is listed below with its old and new text:
// the old one must be what expected.js holds, the new one what the library
// gives. Then Log.warnOnce (test.sh checks the log), and Paths: the state
// folder from the StateDir pragma, made private by prepare() also when it
// was there.
ShellRoot {
    id: root

    // [function, input, old, new]: the behaviour changes of the single
    // entity table (plain: &nbsp; now decoded; firstLine: numeric and
    // any-case entities now decoded) and of PeekView's escape (> now &gt;,
    // the same glyph in StyledText)
    readonly property var changes: [
        ["plain", "&nbsp;", "&nbsp;", ""],
        ["plain", "a&nbsp;&nbsp;b", "a&nbsp;&nbsp;b", "a b"],
        ["plain", "&NBSP;x", "&NBSP;x", "x"],
        ["plain", "&nbsp;\nnext", "&nbsp; next", "next"],
        ["firstLine", "&LT;x&GT;", "&LT;x&GT;", "<x>"],
        ["firstLine", "&Amp; &aMp;", "&Amp; &aMp;", "& &"],
        ["firstLine", "&#x27;", "&#x27;", "'"],
        ["firstLine", "&#X41;", "&#X41;", "A"],
        ["firstLine", "&#65;", "&#65;", "A"],
        ["firstLine", "&#1114111;", "&#1114111;", "􏿿"],
        ["firstLine", "&#X1f600;", "&#X1f600;", "😀"],
        ["firstLine", "&#128512;", "&#128512;", "😀"],
        ["firstLine", "&NBSP;x", "&NBSP;x", "x"],
        ["firstLine", "&#160;", "&#160;", ""],
        ["firstLine", "日本 &#x1F600; 😀", "日本 &#x1F600; 😀", "日本 😀 😀"],
        ["firstLine", "&#10;next", "&#10;next", "next"],
        ["firstLine", "first&#10;second", "first&#10;second", "first"],
        ["firstLine", "&#9;tab", "&#9;tab", "tab"],
        ["chars", ">", ">", "&gt;"]
    ]

    property int used: 0
    // Paths.prepare's exit code (-1: not yet) and the modes read after it
    property int prepared: -1
    property var modes: null

    function show(s) {
        return JSON.stringify(s);
    }

    function check(fn, inputs, olds, run) {
        for (let i = 0; i < inputs.length; i++) {
            const input = inputs[i];
            const change = changes.find(c => c[0] === fn && c[1] === input);
            let want = olds[i];
            if (change) {
                used++;
                t.ok(`${fn}(${show(input)}): the change list's old text is expected.js's`, change[2] === olds[i], `list ${show(change[2])}, expected.js ${show(olds[i])}`);
                want = change[3];
            }
            t.check(`${fn}(${show(input)})`, run(input), want);
        }
    }

    Runner {
        id: t

        prefix: "lib: "
        steps: [() => {
                root.check("percent", Cases.percent, Expected.old.percent, x => Format.percent(x));
                root.check("plain", Cases.markup, Expected.old.plain, x => Markup.plain(x));
                root.check("firstLine", Cases.markup, Expected.old.firstLine, x => Markup.firstLine(x));
                root.check("escape", Cases.escape, Expected.old.escape, x => Markup.escaped(x));
                root.check("chars", Cases.chars, Expected.old.chars, x => Markup.escaped(x));
                t.check("every listed change was an input", root.used, root.changes.length);
                // The table: these names, in any case; nothing from Object's prototype
                t.check("the entity table", Object.keys(Markup.named).sort().join(" "), "amp apos gt lt nbsp quot");
                t.check("decode, any case and numeric", Markup.decode("&AMP;&Lt;&gT;&QUOT;&Apos;&NbSp;&#38;&#x26;&#X26;"), "&<>\"' &&&");
                // test.sh wants exactly: brightness w1, wallpaper w2, brightness w3,
                // a-b w4, a w5, __proto__ w6, t w7, constructor w8
                Log.warnOnce("brightness", "k", "w1");
                Log.warnOnce("brightness", "k", "w1 again");
                Log.warnOnce("wallpaper", "k", "w2");
                Log.warnOnce("brightness", "k2", "w3");
                Log.warnOnce("wallpaper", "k", "w2 again");
                Log.warnOnce("a-b", "c", "w4");
                Log.warnOnce("a", "b-c", "w5");
                Log.warnOnce("__proto__", "x", "w6");
                Log.warnOnce("t", "constructor", "w7");
                Log.warnOnce("t", "constructor", "w7 again");
                Log.warnOnce("constructor", "toString", "w8");
                Log.warnOnce("a-b", "c", "w4 again");
                t.check("Paths.state: the StateDir pragma's folder", Paths.state, Quickshell.env("XDG_STATE_HOME") + "/myelin");
                // Quickshell made it on that read; open it up, as a umask would
                const h = t.run(`chmod 755 "${Paths.state}"`);
                return t.waitFor(() => h.done && h.code === 0, 5000, "the folder opened");
            }, () => {
                Paths.prepare(Paths.state, [Paths.state + "/f"], code => root.prepared = code);
                return t.waitFor(() => root.prepared === 0, 5000, "prepare()");
            }, () => {
                root.modes = t.run(`stat -c %a "${Paths.state}" "${Paths.state}/f"`);
                return t.waitFor(() => root.modes.done, 5000, "the modes");
            }, () => {
                t.check("prepare(): the folder 700 though it was there, the file 600", root.modes.out.trim().split("\n"), ["700", "600"]);
            }]
    }
}

//@ pragma StateDir $BASE/myelin
import QtCore
import QtQuick
import Quickshell
import Quickshell.Io

import qs.lib
import qs.testlib

import "cases.js" as Cases
import "expected.js" as Expected

// lib/ (Format, Markup, Log) over cases.js against expected.js, except the
// outputs `changes` lists. Then Log.warnOnce (test.sh checks the log), and
// Paths: the state folder from the StateDir pragma, made private by prepare()
// also when it exists; local() of the URL StandardPaths gives for a command in
// a folder named with "#", "%" and a space, and url() of an image in that
// folder, which an Image loads; the XDG folders. StateFile: a file parse() refuses stays as it is,
// flush() writes a pending save at once, a new path is read afresh.
ShellRoot {
    id: root

    // [function, input, expected.js's output, lib/'s]: plain decodes &nbsp;,
    // both HTML 4's names, firstLine numeric and any-case entities, chars
    // escapes > (the same glyph in StyledText)
    readonly property var changes: [
        ["plain", "&hellip;", "&hellip;", "…"],
        ["firstLine", "&hellip;", "&hellip;", "…"],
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
    // A folder whose name a file URL must encode
    readonly property string oddDir: Quickshell.env("HOME") + "/a#b%25c d?é"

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

    // parse(): "" and text starting with "ok" are its own, anything else broken
    component Store: StateFile {
        property int loads: 0

        parse: text => text === "" || text.startsWith("ok") ? {} : null
        serialize: () => "ok written"
        loaded: value => loads++
    }

    Store {
        id: brokenStore
    }

    Store {
        id: emptyStore
    }

    // Read at once by readNow(). blockAllReads: blockLoading blocks only the
    // first read; a later reload() reads in the background and text() still
    // gives the old text
    FileView {
        id: brokenReader

        path: Quickshell.env("HOME") + "/broken.txt"
        blockAllReads: true
        printErrors: false
    }

    FileView {
        id: emptyReader

        path: Quickshell.env("HOME") + "/empty.txt"
        blockAllReads: true
        printErrors: false
    }

    function readNow(reader: FileView): string {
        reader.reload();
        return reader.text();
    }

    Image {
        id: oddImage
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
                // The table: HTML 4's 252 names and apos; a name as written first, else in lower
                // case; nothing from Object's prototype
                t.check("the entity table's size", Object.keys(Markup.named).length, 253);
                t.check("decode, any case and numeric", Markup.decode("&AMP;&Lt;&gT;&QUOT;&Apos;&NbSp;&#38;&#x26;&#X26;"), "&<>\"' &&&");
                t.check("decode, HTML 4's names", Markup.decode("&eacute;&Eacute;&EACUTE;&copy;&frac12;&sup2;&mdash;&euro;&#39;"), "éÉé©½²—€'");
                t.check("firstLine: entities and <br>", Markup.firstLine("caf&eacute; &copy;<br>next"), "café ©");
                t.check("plain: entities and <br>", Markup.plain("&lt;b&gt;caf&eacute;<br/>&#39;s&nbsp;&hellip;"), "<b>café's …");
                // test.sh checks which of these warn, in order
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
                // Quickshell made it on that read; opened up as a umask would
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
                const h = t.run(`mkdir -p "${root.oddDir}" && printf '#!/bin/sh\\n' > "${root.oddDir}/tool" && chmod +x "${root.oddDir}/tool"`);
                return t.waitFor(() => h.done && h.code === 0, 5000, "the odd folder's tool");
            }, () => {
                t.check("local(): a found command's path, decoded", Paths.local(StandardPaths.findExecutable("tool", [root.oddDir])), root.oddDir + "/tool");
                t.check("local(): an empty URL", Paths.local(StandardPaths.findExecutable("no-such-tool", [root.oddDir])), "");
                t.check("url(): each part percent-encoded", Paths.url("/a b/c#d%e?f"), "file:///a%20b/c%23d%25e%3Ff");
                t.check("url(): \"\" for \"\"", Paths.url(""), "");
                const env = n => Quickshell.env(n);
                t.check("Paths: config, configs, cache and run from the XDG variables", [Paths.config, Array.from(Paths.configs), Paths.cache, Paths.run], [env("XDG_CONFIG_HOME") + "/myelin", [env("XDG_CONFIG_HOME") + "/myelin", env("XDG_CONFIG_DIRS") + "/myelin"], env("XDG_CACHE_HOME") + "/myelin", env("XDG_RUNTIME_DIR") + "/myelin"]);
                t.check("url() and local() give the path back", Paths.local(Paths.url(root.oddDir)), root.oddDir);
                const h = t.run(`printf 'P1\\n1 1\\n1\\n' > "${root.oddDir}/dot.pbm"`);
                return t.waitFor(() => h.done && h.code === 0, 5000, "the odd image");
            }, () => {
                oddImage.source = Paths.url(root.oddDir + "/dot.pbm");
                return t.waitFor(() => oddImage.status !== Image.Loading, 5000, "the odd image loaded");
            }, () => {
                t.check("url(): an Image loads the file", [oddImage.status === Image.Ready, oddImage.sourceSize.width], [true, 1]);
                const home = Quickshell.env("HOME");
                const h = t.run(`printf 'not ours' > "${home}/broken.txt" && : > "${home}/empty.txt" && printf 'ok other' > "${home}/other.txt"`);
                return t.waitFor(() => h.done && h.code === 0, 5000, "the state files");
            }, () => {
                const home = Quickshell.env("HOME");
                brokenStore.path = home + "/broken.txt";
                emptyStore.path = home + "/empty.txt";
                return t.waitFor(() => brokenStore.ready && emptyStore.ready, 5000, "the state files read");
            }, () => {
                const home = Quickshell.env("HOME");
                t.check("StateFile: a file parse() refuses is broken, an empty one isn't", [brokenStore.broken, emptyStore.broken], [true, false]);
                brokenStore.save();
                brokenStore.flush();
                emptyStore.save();
                emptyStore.flush();
                t.check("StateFile: flush() writes the pending save at once", root.readNow(emptyReader), "ok written");
                t.check("StateFile: a broken file is never written", root.readNow(brokenReader), "not ours");
                brokenStore.path = home + "/other.txt";
                t.check("StateFile: a new path is unread and not broken", [brokenStore.ready, brokenStore.broken], [false, false]);
                return t.waitFor(() => brokenStore.ready, 5000, "the new path read");
            }, () => {
                t.check("StateFile: the new path read: loaded() twice, not broken", [brokenStore.loads, brokenStore.broken], [2, false]);
            }]
    }
}

//@ pragma StateDir $BASE/myelin
// The settings engine (services/Settings.qml) in the settings check's light
// config: one case per shell (CASE), each in its own home whose files
// test.sh lays out before the start (user, system, overrides.json). The
// case's steps run in order (tests/lib/Runner.qml); a step that changes a
// file waits for what the change must bring, not for a fixed time.
import QtQuick
import Quickshell
import Quickshell.Io

import qs.modulelist
import qs.registry
import qs.services
import qs.testlib

ShellRoot {
    id: root

    readonly property string kase: Quickshell.env("CASE")
    readonly property string home: Quickshell.env("H")
    readonly property string stateDir: Quickshell.env("XDG_STATE_HOME") + "/myelin"
    readonly property string ov: stateDir + "/overrides.json"
    readonly property string user: Quickshell.env("XDG_CONFIG_HOME") + "/myelin/settings.json"
    readonly property string pretty10: '{\n  "sound": {\n    "step": 10\n  }\n}\n'
    // What Settings had when this root was created (the first frame)
    property var first
    property int valuesChanged: 0
    property int saves: 0
    // Writes started before the state folder was made private
    property int earlyWrites: 0
    // The last run()s, by name
    property var got: ({})
    property var noevent: null

    Connections {
        target: Settings
        function onOverridesSaved() {
            root.saves++;
        }
        function onValuesChanged() {
            root.valuesChanged++;
        }
        function onSavingChanged() {
            if (Settings.saving && !Settings.folderMade)
                root.earlyWrites++;
        }
    }

    function eq(name: string, got: var, want: var): bool {
        return t.check(name, got, want);
    }
    // Every write done (none due, none under way)
    function settled(): bool {
        return !Settings.unsaved && !Settings.saving;
    }
    // Runs the shell commands of `cmds` ({ name: command }), their stdout
    // (one trailing newline cut) into got[name]; waits for all of them
    function cap(cmds: var): var {
        const hs = Object.keys(cmds).map(n => [n, t.run(cmds[n])]);
        return t.waitFor(() => {
            if (!hs.every(([n, h]) => h.done))
                return false;
            const g = Object.assign({}, root.got);
            for (const [n, h] of hs)
                g[n] = h.out.replace(/\n$/, "");
            root.got = g;
            return true;
        }, 5000, "commands " + Object.keys(cmds).join(", "));
    }
    function sh(cmd: string): var {
        const h = t.run(cmd);
        return t.waitFor(() => h.done, 5000, cmd);
    }
    function saved(n: int): var {
        return t.waitFor(() => root.saves >= n && root.settled(), 5000, `write ${n} of overrides.json`);
    }

    readonly property var cases: ({
            // No overrides.json: nothing comes from it
            none: [() => {
                    eq("overrides empty", Settings.overrides, {});
                    eq("not broken", Settings.overridesBroken, false);
                    eq("on", Settings.overridesOn, true);
                    eq("layer default", Settings.layerOf("sound.step"), "default");
                    eq("values = below", JSON.stringify(Settings.values), JSON.stringify(Settings.below));
                    eq("settings.enable default", Settings.values.settings.enable, true);
                    eq("path", Settings.overridesPath, ov);
                }],
            // overrides.json before the start: the first frame has it
            first: [() => {
                    eq("first frame", root.first, 10);
                    eq("value", Settings.valueAt("sound.step"), 10);
                    eq("layer", Settings.layerOf("sound.step"), "override");
                    eq("isOverridden", Settings.isOverridden("sound.step"), true);
                    eq("below", Settings.below.sound.step, 5);
                }],
            // user 7, override 10; the override deleted by hand: 7 (the watch)
            delete: [() => {
                    eq("override wins", Settings.valueAt("sound.step"), 10);
                    eq("below is the user's", Settings.below.sound.step, 7);
                    eq("source", Settings.sourceOf("sound.step"), ov);
                    t.run(`rm -f "${ov}"`);
                    return t.waitFor(() => Settings.valueAt("sound.step") === 7, 5000, "the deletion seen");
                }, () => {
                    eq("after delete", Settings.valueAt("sound.step"), 7);
                    eq("layer user", Settings.layerOf("sound.step"), "user");
                    eq("overrides empty", Settings.overrides, {});
                    t.run(`printf '{"sound":{"step":12}}' > "${ov}"`);
                    return t.waitFor(() => Settings.valueAt("sound.step") === 12, 5000, "the new file seen");
                }, () => {
                    eq("file back (watch survives)", Settings.valueAt("sound.step"), 12);
                }],
            // A bad override falls back to the files, warned with its path
            bad: [() => {
                    eq("fallback to user", Settings.valueAt("sound.max"), 120);
                    eq("kept in overrides", Settings.overrides.sound.max, 300);
                    eq("layer user", Settings.layerOf("sound.max"), "user");
                    eq("good one applies", Settings.valueAt("sound.step"), 9);
                }],
            // settings.overrides false in the user file: ignored
            off: [() => {
                    eq("ignored", Settings.valueAt("sound.step"), 5);
                    eq("overridesOn", Settings.overridesOn, false);
                    eq("kept", Settings.overrides.sound.step, 10);
                    eq("layer", Settings.layerOf("sound.step"), "default");
                    eq("not overridden", Settings.isOverridden("sound.step"), false);
                }],
            // system false, user true: the user's wins
            usertrue: [() => {
                    eq("on", Settings.overridesOn, true);
                    eq("applies", Settings.valueAt("sound.step"), 10);
                    eq("layer of settings.overrides", Settings.layerOf("settings.overrides"), "user");
                }],
            // system false alone
            sysoff: [() => {
                    eq("off", Settings.overridesOn, false);
                    eq("ignored", Settings.valueAt("sound.step"), 5);
                    eq("layer", Settings.layerOf("settings.overrides"), "system");
                }],
            // fileOnly keys in overrides are ignored
            fileonly: [() => {
                    eq("enable stays", Settings.values.settings.enable, true);
                    eq("overrides stays", Settings.values.settings.overrides, true);
                    eq("others apply", Settings.valueAt("sound.step"), 8);
                    eq("not overridden", Settings.isOverridden("settings.enable"), false);
                    eq("layer", Settings.layerOf("settings.enable"), "default");
                    eq("file kept", Settings.overrides.settings.enable, false);
                }],
            // An unknown key: warned, kept
            unknown: [() => {
                    eq("kept", Settings.overrides.ghost.x, 1);
                    eq("others apply", Settings.valueAt("sound.step"), 8);
                }],
            // Broken JSON later: the last good parse kept; then fixed
            broken: [() => {
                    eq("good first", Settings.valueAt("sound.step"), 11);
                    eq("not broken", Settings.overridesBroken, false);
                    // Replaced whole (an editor's save): one read of the broken text
                    t.run(`printf '{"sound": ' > "${ov}.t" && mv "${ov}.t" "${ov}"`);
                    return t.waitFor(() => Settings.overridesBroken, 5000, "the broken file seen");
                }, () => {
                    eq("broken", Settings.overridesBroken, true);
                    eq("last good kept", Settings.valueAt("sound.step"), 11);
                    eq("overrides kept", Settings.overrides, {
                        sound: {
                            step: 11
                        }
                    });
                    // Broken past the read after the change settles (300 ms
                    // on): that one warns (test.sh: once)
                    return t.hold(800);
                }, () => {
                    // Replaced whole too: an in-place write can be read
                    // empty first (another "not valid JSON")
                    t.run(`printf '{"sound":{"step":13}}' > "${ov}.t" && mv "${ov}.t" "${ov}"`);
                    return t.waitFor(() => !Settings.overridesBroken && Settings.valueAt("sound.step") === 13, 5000, "the fixed file seen");
                }, () => {
                    eq("fixed", Settings.overridesBroken, false);
                    eq("new value", Settings.valueAt("sound.step"), 13);
                }],
            // Why overrides.json can't be used, in the refusal
            denied: [() => {
                    eq("not broken", Settings.overridesBroken, false);
                    Settings.overridesFailed(FileViewError.PermissionDenied);
                    eq("problem", [Settings.overridesBroken, Settings.overridesProblem], [true, "can't be read: permission denied"]);
                    eq("refusal", Settings.setOverride("sound.step", 10), `${ov} can't be read: permission denied: fix or delete it`);
                    eq("reset refused", Settings.resetOverride("sound.step"), `${ov} can't be read: permission denied: fix or delete it`);
                    Settings.overridesFailed(FileViewError.NotAFile);
                    eq("not a file", Settings.overridesProblem, "is not a file");
                    Settings.overridesFailed(FileViewError.FileNotFound);
                    eq("missing: fine", Settings.overridesBroken, false);
                }],
            notobject: [() => {
                    eq("problem", [Settings.overridesBroken, Settings.overridesProblem], [true, "doesn't hold a settings object"]);
                    eq("refusal", Settings.setOverride("sound.step", 10), `${ov} doesn't hold a settings object: fix or delete it`);
                }],
            // Broken at the start
            brokenstart: [() => {
                    eq("broken", Settings.overridesBroken, true);
                    eq("empty", Settings.overrides, {});
                    eq("default", Settings.valueAt("sound.step"), 5);
                }],
            // Shadowed keys named at the start (system sets sound.step, user sound.max)
            shadow: [() => {
                    eq("step", Settings.valueAt("sound.step"), 20);
                    eq("max", Settings.valueAt("sound.max"), 130);
                }],
            // The state folder removed while the shell runs (its watch goes
            // with it), made again and overrides.json written: unseen until
            // a reload
            later: [() => {
                    eq("none", Settings.valueAt("sound.step"), 5);
                    return sh(`rm -r "${stateDir}"`);
                }, () => sh(`mkdir -p "${stateDir}" && printf '{"sound":{"step":14}}' > "${ov}"`), () => t.hold(800), () => {
                    eq("unwatched", Settings.valueAt("sound.step"), 5);
                    Settings.reloadAll();
                    return t.waitFor(() => Settings.valueAt("sound.step") === 14, 5000, "the reload");
                }, () => {
                    eq("after reload", Settings.valueAt("sound.step"), 14);
                }],
            // set: at once; the file nested and pretty after the debounce,
            // the folder made 0700 before the write (Quickshell makes it at
            // start with the umask's mode: opened here, as a umask would)
            set: [() => cap({
                        pre: `chmod 755 "${stateDir}" && echo opened`
                    }), () => {
                    eq("folder there, opened", root.got.pre, "opened");
                    eq("set", Settings.setOverride("sound.step", 10), "");
                    eq("at once", Settings.valueAt("sound.step"), 10);
                    eq("layer", Settings.layerOf("sound.step"), "override");
                    eq("one values change", root.valuesChanged, 1);
                    return saved(1);
                }, () => {
                    eq("saved once", root.saves, 1);
                    eq("no error", Settings.saveError, "");
                    return cap({
                        file: `cat "${ov}"; echo`,
                        mode: `stat -c %a "${stateDir}"`
                    });
                }, () => {
                    eq("file", root.got.file, root.pretty10);
                    eq("folder 0700", root.got.mode, "700");
                    eq("no write before the folder was private", root.earlyWrites, 0);
                    eq("values changes", root.valuesChanged, 1);
                }],
            // The state folder removed before the first write: the write
            // makes it 0700 again and starts the file's watch (an edit by
            // hand is seen)
            remade: [() => sh(`rm -r "${stateDir}"`), () => {
                    eq("set", Settings.setOverride("sound.step", 10), "");
                    return saved(1);
                }, () => cap({
                        mode: `stat -c %a "${stateDir}"`
                    }), () => {
                    eq("folder 0700", root.got.mode, "700");
                    eq("no write before the folder was private", root.earlyWrites, 0);
                    t.run(`printf '{"sound":{"step":33}}' > "${ov}.t" && mv "${ov}.t" "${ov}"`);
                    return t.waitFor(() => Settings.valueAt("sound.step") === 33, 5000, "the edit by hand seen");
                }, () => eq("watched", Settings.valueAt("sound.step"), 33)],
            // Back to the files' value: the key goes, {} stays
            back: [() => {
                    eq("set", Settings.setOverride("sound.step", 10), "");
                    eq("set other", Settings.setOverride("sound.mic", false), "");
                    return saved(1);
                }, () => {
                    eq("back", Settings.setOverride("sound.step", 5), "");
                    eq("not overridden", Settings.isOverridden("sound.step"), false);
                    eq("other stays", Settings.overrides, {
                        sound: {
                            mic: false
                        }
                    });
                    eq("mic back", Settings.setOverride("sound.mic", true), "");
                    eq("empty", Settings.overrides, {});
                    return saved(2);
                }, () => cap({
                        file: `cat "${ov}"`
                    }), () => {
                    eq("file {}", root.got.file, "{}");
                }],
            // A change undone before its write: nothing to write (FileView
            // would signal nothing), later changes still written
            undo: [() => {
                    Settings.setOverride("sound.step", 10);
                    return saved(1);
                }, () => {
                    eq("first saved", root.saves, 1);
                    Settings.setOverride("sound.step", 12);
                    Settings.setOverride("sound.step", 10);
                    // past the debounce: the flush finds the file's text
                    return t.hold(700);
                }, () => {
                    eq("no write for the same text", [root.saves, Settings.saving, Settings.unsaved], [1, false, false]);
                    Settings.setOverride("sound.step", 13);
                    Settings.flush();
                    return saved(2);
                }, () => {
                    eq("next one written", root.saves, 2);
                    return cap({
                        file: `cat "${ov}"`
                    });
                }, () => {
                    eq("file 13", root.got.file.includes('"step": 13'), true);
                }],
            // Five sets within the debounce write once
            debounce: [() => {
                    for (let i = 1; i <= 5; i++)
                        Settings.setOverride("sound.step", 10 + i);
                    eq("values changes", root.valuesChanged, 5);
                    return t.hold(150);
                }, () => {
                    eq("nothing written yet", root.saves, 0);
                    return saved(1);
                }, () => t.hold(500), () => {
                    eq("one write", root.saves, 1);
                    return cap({
                        file: `cat "${ov}"`
                    });
                }, () => {
                    eq("last value", root.got.file.includes('"step": 15'), true);
                }],
            // An own save isn't merged again; a change made while the
            // watch reads the last save survives
            own: [() => {
                    // The first write makes the folder
                    eq("first", Settings.setOverride("sound.step", 7), "");
                    return saved(1);
                }, () => {
                    eq("first saved", root.saves, 1);
                    eq("set A", Settings.setOverride("sound.step", 10), "");
                    Settings.flush();
                    // A's write is under way: an edit by hand read now is
                    // skipped (the write lands after it and wins)
                    Settings.takeOverrides('{"sound":{"step":44}}');
                    eq("set B", Settings.setOverride("sound.step", 20), "");
                    Settings.flush();
                    eq("set C", Settings.setOverride("sound.step", 30), "");
                    eq("set B again", Settings.setOverride("sound.step", 20), "");
                    Settings.flush();
                    return saved(3);
                }, () => t.hold(300), () => {
                    eq("B holds", Settings.valueAt("sound.step"), 20);
                    eq("values changes (one per set)", root.valuesChanged, 5);
                    eq("A and the last B saved (one write at a time)", root.saves, 3);
                    // A stale read of an older own save after the last one
                    Settings.takeOverrides('{\n  "sound": {\n    "step": 10\n  }\n}\n');
                    return t.hold(200);
                }, () => {
                    eq("stale own read skipped", Settings.valueAt("sound.step"), 20);
                    eq("no merge for it", root.valuesChanged, 5);
                    return cap({
                        file: `cat "${ov}"`
                    });
                }, () => {
                    eq("file B", root.got.file.includes('"step": 20'), true);
                }],
            // An edit by hand after a save is seen (the watch survives the
            // atomic rename); an own save swaps the inode
            external: [() => {
                    eq("set", Settings.setOverride("sound.step", 10), "");
                    return saved(1);
                }, () => {
                    t.run(`printf '{"sound":{"step":33}}' > "${ov}.t" && mv "${ov}.t" "${ov}"`);
                    return t.waitFor(() => Settings.valueAt("sound.step") === 33, 5000, "the renamed file seen");
                }, () => {
                    eq("renamed in", Settings.valueAt("sound.step"), 33);
                    t.run(`printf '{"sound":{"step":34}}' > "${ov}"`);
                    return t.waitFor(() => Settings.valueAt("sound.step") === 34, 5000, "the written file seen");
                }, () => {
                    eq("written in", Settings.valueAt("sound.step"), 34);
                    eq("set again", Settings.setOverride("sound.mic", false), "");
                    return saved(2);
                }, () => cap({
                        file: `cat "${ov}"`
                    }), () => {
                    eq("keeps both", JSON.parse(root.got.file), {
                        sound: {
                            step: 34,
                            mic: false
                        }
                    });
                }],
            // In-place writes in a row, each over 64 KiB (a read can start
            // before the write ends): each one ends at its value with no
            // problem left. Without the read after a change settles, a read
            // that starts mid-write keeps half the text ("not valid JSON")
            // and the rest of the write starts no new read: the value stays
            // the old one.
            loaded: (() => {
                    const rounds = [31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46];
                    const steps = [() => {
                            eq("set", Settings.setOverride("sound.step", 10), "");
                            return saved(1);
                        }];
                    for (const v of rounds)
                        steps.push(() => {
                            t.run(`printf '{"sound":{"step":%d}%80000s}' ${v} '' > "${ov}"`);
                            return t.waitFor(() => Settings.valueAt("sound.step") === v, 3000, `write ${v} seen`);
                        });
                    steps.push(() => {
                        eq("ends at the last write", Settings.valueAt("sound.step"), rounds[rounds.length - 1]);
                        eq("no problem left", Settings.overridesProblem, "");
                    });
                    return steps;
                })(),
            // A change only the read after a change settles finds
            // (noevent.py: one watched write, then an mmap edit after the
            // shell read it): without that read the first text stays
            recheck: [() => {
                    eq("start", Settings.valueAt("sound.step"), 21);
                    // (no change of the start still settling)
                    return t.hold(800);
                }, () => {
                    root.noevent = t.run(`python3 -B "${Quickshell.shellDir}/noevent.py" "${ov}" '{"sound":{"step":22}}' 22 23`);
                    return t.waitFor(() => root.noevent.done, 15000, "noevent.py");
                }, () => {
                    eq("noevent.py", [root.noevent.code, root.noevent.err], [0, ""]);
                    return t.waitFor(() => Settings.valueAt("sound.step") === 23, 3000, "the unwatched change seen");
                }, () => eq("the second read took it", Settings.valueAt("sound.step"), 23)],
            // An own save replaces the file (atomic: a new inode)
            atomic: [() => cap({
                        ino0: `stat -c %i "${ov}"`
                    }), () => {
                    eq("set", Settings.setOverride("sound.step", 10), "");
                    return saved(1);
                }, () => cap({
                        ino1: `stat -c %i "${ov}"`
                    }), () => {
                    t.ok("file there before", root.got.ino0 !== "", "no file");
                    t.ok("new inode", root.got.ino0 !== root.got.ino1, `${root.got.ino0} ${root.got.ino1}`);
                    eq("saved", root.saves, 1);
                }],
            // Refusals, the file untouched
            refuse: [() => cap({
                        sum0: `md5sum < "${ov}"; stat -c %Y.%i "${ov}"`
                    }), () => {
                    eq("list", Settings.setOverride("dock.sections", []), "dock.sections is a list: edit it in the settings file");
                    eq("fileOnly", Settings.setOverride("settings.enable", false), "settings.enable is read from the settings files only");
                    eq("fileOnly 2", Settings.setOverride("settings.overrides", false), "settings.overrides is read from the settings files only");
                    eq("unknown", Settings.setOverride("ghost.x", 1), "unknown key ghost.x");
                    eq("range", Settings.setOverride("sound.max", 300), "sound.max should be at most 150, not 300");
                    eq("kind", Settings.setOverride("sound.step", "x"), "sound.step should be number, not string");
                    eq("enum", Settings.setOverride("island.motion", "wild"), 'island.motion should be one of "full", "reduced", "off", not "wild"');
                    eq("undefined", Settings.setFromText("sound.step", "undefined"), "no value for sound.step");
                    eq("not json", Settings.setFromText("sound.step", "ten"), "not JSON: ten");
                    eq("values (refusals change nothing)", root.valuesChanged, 0);
                    Settings.flush();
                    return t.hold(600);
                }, () => cap({
                        sum1: `md5sum < "${ov}"; stat -c %Y.%i "${ov}"`
                    }), () => {
                    eq("file untouched", root.got.sum1, root.got.sum0);
                    eq("no save", root.saves, 0);
                    eq("string as is", Settings.setFromText("clock.time", "H:mm"), "");
                    eq("string kept", Settings.valueAt("clock.time"), "H:mm");
                    eq("json string", Settings.setFromText("clock.date", '"ddd d"'), "");
                    eq("json string read", Settings.valueAt("clock.date"), "ddd d");
                    eq("number for string as is", Settings.setFromText("clock.time", "12"), "");
                    eq("number kept as text", Settings.valueAt("clock.time"), "12");
                    eq("bool", Settings.setFromText("sound.mic", "false"), "");
                    eq("bool read", Settings.valueAt("sound.mic"), false);
                    eq("resetAll", Settings.resetAll(), "");
                    eq("values changes", root.valuesChanged, 5);
                    eq("all back", Settings.valueAt("clock.time"), "HH:mm");
                }],
            // A broken overrides.json: set, reset, resetAll refused; its bytes kept
            brokenset: [() => cap({
                        sum0: `md5sum < "${ov}"`
                    }), () => {
                    const why = `${ov} is not valid JSON: fix or delete it`;
                    eq("set", Settings.setOverride("sound.step", 10), why);
                    eq("reset", Settings.resetOverride("sound.step"), why);
                    eq("resetAll", Settings.resetAll(), why);
                    Settings.flush();
                    return t.hold(600);
                }, () => cap({
                        sum1: `md5sum < "${ov}"`
                    }), () => {
                    eq("bytes kept", root.got.sum1, root.got.sum0);
                    eq("no save", root.saves, 0);
                }],
            // settings.overrides false: set refused, reset cleans
            offset: [() => {
                    eq("set", Settings.setOverride("sound.step", 10), `settings.overrides is false (in ${root.user}): the settings are read-only`);
                    eq("reset", Settings.resetOverride("sound.step"), "");
                    return saved(1);
                }, () => cap({
                        file: `cat "${ov}"`
                    }), () => {
                    eq("cleaned", JSON.parse(root.got.file), {
                        sound: {
                            max: 120
                        }
                    });
                }],
            // A reset of an unknown key takes it out
            resetunknown: [() => {
                    eq("reset", Settings.resetOverride("ghost.x"), "");
                    eq("gone", Settings.overrides, {
                        sound: {
                            step: 8
                        }
                    });
                    return saved(1);
                }, () => cap({
                        file: `cat "${ov}"`
                    }), () => {
                    eq("file", JSON.parse(root.got.file), {
                        sound: {
                            step: 8
                        }
                    });
                }],
            // A write that fails: saveError, the value holds
            savefail: [() => {
                    eq("not broken", Settings.overridesBroken, false);
                    eq("set", Settings.setOverride("sound.step", 10), "");
                    return t.waitFor(() => Settings.saveError !== "", 5000, "the failed write");
                }, () => {
                    t.ok("saveError", Settings.saveError.startsWith(ov + ": "), Settings.saveError);
                    eq("value holds", Settings.valueAt("sound.step"), 10);
                }],
            // The state folder can't be made
            mkdirfail: [() => {
                    eq("set", Settings.setOverride("sound.step", 10), "");
                    return t.waitFor(() => Settings.saveError !== "", 5000, "the failed mkdir");
                }, () => {
                    eq("saveError", Settings.saveError, `can't make ${root.stateDir}`);
                    eq("value holds", Settings.valueAt("sound.step"), 10);
                    eq("no save", root.saves, 0);
                }],
            // A valid set warns nothing (the file's bad key warned at the start only)
            quiet: [() => {
                    Settings.setOverride("sound.step", 10);
                    Settings.setOverride("sound.mic", false);
                    Settings.resetOverride("sound.step");
                    return saved(1);
                }, () => {
                    eq("written", root.saves, 1);
                }],
            // Every key once, in the schema's order; labels and docs;
            // derived enables labelled; steps; groups cover the core's words
            entries: [() => {
                    const keys = Settings.entries.map(e => e.key);
                    const rules = Object.keys(Settings.rules);
                    eq("every rule once", keys.slice().sort(), rules.slice().sort());
                    eq("no duplicates", new Set(keys).size, keys.length);
                    t.ok("every label", Settings.entries.every(e => e.label.trim() !== ""), Settings.entries.filter(e => e.label.trim() === "").map(e => e.key));
                    t.ok("every doc", Settings.entries.every(e => e.doc.trim() !== ""), Settings.entries.filter(e => e.doc.trim() === "").map(e => e.key));
                    const net = Settings.entries.find(e => e.key === "network.enable");
                    eq("derived enable", [net.module, net.label, net.doc], ["network", "Network", "the network module; `false` turns it off."]);
                    const mods = Settings.entries.filter(e => e.module !== "");
                    t.ok("module's enable first", Array.from(Modules.all).every(m => (mods.find(e => e.module === m.name)?.key ?? m.enableKey) === m.enableKey), "");
                    eq("core first", Settings.entries.findIndex(e => e.module !== "") === Settings.entries.filter(e => e.module === "").length, true);
                    eq("step island.scale", Settings.entries.find(e => e.key === "island.scale").step, 0.05);
                    eq("step none", Settings.entries.find(e => e.key === "sound.step").step, 0);
                    // A number key is whole or has a step: the page's stepper moves by it
                    const defaultOf = key => key.split(".").reduce((o, w) => o?.[w], Settings.defaults);
                    eq("every number whole or stepped", Settings.entries.filter(e => typeof defaultOf(e.key) === "number" && !e.integer && !(e.step > 0)).map(e => e.key), []);
                    eq("fileOnly", Settings.entries.filter(e => e.fileOnly).map(e => e.key), ["settings.enable", "settings.overrides"]);
                    eq("advanced", Settings.entries.find(e => e.key === "clipboard.pasteDelay").advanced, true);
                    const big = Settings.entries.filter(e => !e.advanced && (Settings.rules[e.key].oneOf ?? []).length > 4).map(e => e.key);
                    eq("no shown enum over 4 choices", big, []);
                    const words = CoreSettings.groups.filter(g => !g.modules).reduce((a, g) => a.concat(g.words), []);
                    eq("group words once", new Set(words).size, words.length);
                    const core = [...new Set(Settings.entries.filter(e => e.module === "").map(e => e.key.split(".")[0]))];
                    eq("every core word in a group", core.filter(w => !words.includes(w)), []);
                    eq("no group word without keys", words.filter(w => !core.includes(w)), []);
                    eq("one modules slot", CoreSettings.groups.filter(g => g.modules).length, 1);
                    // advanced, needs, shownAs (Key) carried into the entries
                    eq("advanced: 24 keys", Settings.entries.filter(e => e.advanced).length, 24);
                    eq("needs carried", Settings.entryOf["idle.dim"].needs, {
                        key: "idle.lock",
                        not: 0
                    });
                    eq("needs: 11 greyed, 6 hidden", [Settings.entries.filter(e => e.needs && !e.needs.hide).length, Settings.entries.filter(e => e.needs?.hide).length], [11, 6]);
                    eq("shownAs carried", Settings.entryOf["island.scale"].shownAs, {
                        unit: "%",
                        factor: 100,
                        step: 5
                    });
                    eq("no shownAs: null", Settings.entryOf["sound.max"].shownAs, null);
                    // needs naming no key, or not one way: a problem, the key kept without it
                    const one = (needs, extra) => Settings.build([Object.assign({
                                key: "zz.a",
                                value: 1,
                                integer: true,
                                label: "A",
                                doc: "a.",
                                needs: needs
                            }, extra ?? {}),
                            {
                                key: "zz.b",
                                value: 0,
                                integer: true,
                                label: "B",
                                doc: "b."
                            }
                        ], []);
                    const ghost = one({
                        key: "zz.ghost",
                        not: 0
                    });
                    eq("needs: unknown key a problem", ghost.problems, ["core: key zz.a needs zz.ghost, which is no key"]);
                    eq("needs: unknown key, the key stays", [ghost.entries.map(e => e.key), ghost.entries[0].needs], [["zz.a", "zz.b"], null]);
                    const later = one({
                        key: "zz.b",
                        not: 0
                    });
                    eq("needs: a key declared later is fine", [later.problems, later.entries[0].needs], [[],
                        {
                            key: "zz.b",
                            not: 0
                        }
                    ]);
                    eq("needs: two ways a problem", one({
                        key: "zz.b",
                        not: 0,
                        value: 1
                    }).problems, ["core: key zz.a: needs takes one of value, not, has, not 2"]);
                    eq("needs: none a problem", one({
                        key: "zz.b"
                    }).problems, ["core: key zz.a: needs takes one of value, not, has, not 0"]);
                    eq("shownAs: no factor a problem", one(null, {
                        shownAs: {
                            unit: "min",
                            step: 1
                        }
                    }).problems, ["core: key zz.a: shownAs needs a unit, a factor and a step above 0"]);
                    const mod = Settings.build([], [
                        {
                            name: "zm",
                            prefixes: ["zm"],
                            barParts: [],
                            settings: [
                                {
                                    key: "zm.x",
                                    value: true,
                                    label: "X",
                                    doc: "x.",
                                    needs: {
                                        key: "zm.ghost",
                                        value: true
                                    }
                                }
                            ],
                            enableKey: "zm.enable",
                            panels: [
                                {
                                    title: "Zm"
                                }
                            ],
                            sections: []
                        }
                    ]);
                    eq("needs: a module's unknown key", mod.problems, ["module zm: key zm.x needs zm.ghost, which is no key"]);
                    // needsMet: by the value in effect (idle.lock 900, bar.left a list)
                    eq("needsMet: not", [Settings.needsMet({
                            key: "idle.lock",
                            not: 0
                        }), Settings.needsMet({
                            key: "idle.lock",
                            not: 900
                        })], [true, false]);
                    eq("needsMet: value", [Settings.needsMet({
                            key: "idle.lock",
                            value: 900
                        }), Settings.needsMet({
                            key: "idle.lock",
                            value: 0
                        })], [true, false]);
                    eq("needsMet: has", [Settings.needsMet({
                            key: "bar.left",
                            has: Settings.valueAt("bar.left")[0]
                        }), Settings.needsMet({
                            key: "bar.left",
                            has: "ghost"
                        })], [true, false]);
                    eq("needsMet: none", Settings.needsMet(null), true);
                    eq("needsText: the label", Settings.needsText(Settings.entryOf["idle.dim"].needs), "Needs Lock after");
                    eq("needsText: its own", Settings.needsText(Settings.entryOf["wallpaper.interval"].needs), "Needs timed rotation");
                    // shownAs both ways: seconds as minutes, fractions as percents
                    eq("toShown: minutes", [Settings.toShown("idle.lock", 900), Settings.toShown("idle.lock", 90)], [15, 1.5]);
                    eq("toShown: anything but a number as it is", [Settings.toShown("idle.lock", undefined) === undefined, Settings.toShown("idle.lock", "x")], [true, "x"]);
                    eq("fromShown: seconds", [Settings.fromShown("idle.lock", 15), Settings.fromShown("idle.lock", 16), Settings.fromShown("idle.lock", 1440)], [900, 960, 86400]);
                    eq("fromShown: a whole number of seconds", Settings.fromShown("idle.lock", 0.123), 7);
                    eq("toShown: percent", [Settings.toShown("island.scale", 1.15), Settings.toShown("island.opacity", 0.97), Settings.toShown("idle.dimOpacity", 0.6)], [115, 97, 60]);
                    eq("fromShown: fraction", [Settings.fromShown("island.scale", 115), Settings.fromShown("island.opacity", 97), Settings.fromShown("island.radius", 110)], [1.15, 0.97, 1.1]);
                    eq("round trip", [0.8, 0.85, 1.05, 1.15, 1.35, 1.5].map(v => Settings.fromShown("island.scale", Settings.toShown("island.scale", v))), [0.8, 0.85, 1.05, 1.15, 1.35, 1.5]);
                    eq("no shownAs: as it is", [Settings.toShown("sound.max", 120), Settings.fromShown("sound.max", 120)], [120, 120]);
                }],
            // Issues per key, the topmost layer's; a good value above clears
            // a lower one's; the names left out listed
            issues: [() => {
                    const sys = root.home + "/xdg/myelin/settings.json";
                    eq("max: user's", Settings.issues["sound.max"], {
                        path: user,
                        value: 300,
                        text: "should be at most 150, not 300"
                    });
                    eq("step: cleared by the user's 7", Settings.issues["sound.step"], undefined);
                    eq("mic: override's", Settings.issues["sound.mic"], {
                        path: ov,
                        value: 3,
                        text: "should be boolean, not number"
                    });
                    eq("left: names", Settings.issues["bar.left"], {
                        path: user,
                        names: ["ghost", "ghost2"]
                    });
                    eq("file issues hold the system mic", Settings.fileIssues["sound.mic"].path, sys);
                    eq("set clears", Settings.setOverride("sound.max", 120), "");
                    eq("max: none", Settings.issues["sound.max"], undefined);
                    eq("reset brings it back", Settings.resetOverride("sound.max"), "");
                    eq("max: back", Settings.issues["sound.max"]?.value, 300);
                    eq("mic set clears the override's", Settings.setOverride("sound.mic", false), "");
                    eq("mic: none (override good)", Settings.issues["sound.mic"], undefined);
                    Settings.resetOverride("sound.mic");
                    eq("mic: system's again", Settings.issues["sound.mic"]?.path, sys);
                }],
            // ipc: test.sh calls the IPC meanwhile; ends when test.sh stops it
            ipc: [() => t.waitFor(() => false, 120000, "the end of the ipc phase")]
        })

    Runner {
        id: t

        prefix: "engine/" + root.kase + ": "
        autoStart: false
    }

    Component.onCompleted: {
        first = Settings.valueAt("sound.step");
        if (!(kase in cases)) {
            t.ok("case exists", false, kase);
            return;
        }
        t.steps = cases[kase];
        Qt.callLater(t.start);
    }
}

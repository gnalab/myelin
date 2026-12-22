pragma ComponentBehavior: Bound
pragma Singleton

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io

import qs.lib
import qs.services

// Wallpaper picks: the images in wallpaper.folder (FolderListModel, not recursive, watched) and the
// path each output shows; WallpaperWindow draws them. A folder missing at start or on a
// wallpaper.folder change lists nothing until restart or the next change.
//
// Picks are kept in $XDG_STATE_HOME/myelin/wallpaper.json (else ~/.local/state/myelin/):
// { path, outputs: { <output>: path } }; folder 0700, file 600, nothing written before the read,
// and a file in another format is never overwritten (picks then last until exit). A pick is decoded
// small first and saved only if it loads. Rotation (wallpaper.rotate): "timed" every
// wallpaper.interval minutes, "login" once per boot (boot id marker in $XDG_RUNTIME_DIR/myelin);
// with perScreen each output gets its own image. Calls before `ready` wait for it. The singleton
// outlives the module; rotation checks `moduleOn`.
Singleton {
    id: root

    readonly property var config: Settings.values.wallpaper
    readonly property bool moduleOn: Settings.moduleOn("wallpaper")

    // What the package's Qt image plugins read (qtbase, qtsvg, qtimageformats, kimageformats);
    // only these are listed and accepted
    readonly property list<string> formats: ["jpg", "jpeg", "png", "webp", "bmp", "gif", "tif", "tiff", "avif", "jxl", "heic", "heif", "svg"]

    readonly property string dir: Paths.expand(config.folder)

    // Sorted by name: [{ path, name }]
    property var items: []

    // For the picker: [{ name (output), label (model, plus output name when two share it), aspect }]
    readonly property var screens: {
        const all = [];
        for (const s of Quickshell.screens)
            all.push(s);
        return all.map(s => ({
                    name: s.name,
                    label: s.model === "" ? s.name : all.filter(o => o.model === s.model).length > 1 ? `${s.model} · ${s.name}` : s.model,
                    aspect: s.height > 0 ? s.width / s.height : 16 / 9
                }));
    }

    // Shared pick and per-output picks
    property string path: ""
    property var outputs: ({})

    // Picker preview, shown on previewOutput ("" = every output) while set
    property string previewPath: ""
    property string previewOutput: ""
    // Preview ended while its pick was being checked: kept until then so the old image doesn't
    // flash back
    property bool previewHeld: false

    readonly property string stateDir: Paths.state
    readonly property string statePath: stateDir + "/wallpaper.json"
    readonly property string runtimeBase: Quickshell.env("XDG_RUNTIME_DIR") ?? ""
    readonly property string runDir: runtimeBase !== "" ? runtimeBase + "/myelin" : stateDir + "/run"
    readonly property string loginMarker: runDir + "/wallpaper-login"

    property bool stateRead: false
    // The file could not be read as picks: never written
    property bool broken: false
    // Checked with `test -d` for `checkedDir`: FolderListModel given a missing folder lists the
    // shell's own folder at start, and later stays empty and never gets ready
    property bool dirExists: false
    property string checkedDir: ""
    property string checkingDir: ""
    readonly property bool dirChecked: checkedDir === dir
    // The model holds our folder and isn't loading (Ready, or Null when unreadable)
    readonly property bool listed: dirChecked && (!dirExists || folder.status !== FolderListModel.Loading && samePath(String(folder.folder), dir))
    // relist() ran after `listed`
    property bool itemsCurrent: false
    readonly property bool ready: stateRead && itemsCurrent

    property var pending: []

    // Picks decoded one after another: [{ file, done }]
    property var probes: []

    // Names may hold "#", "?", "%"
    function url(p: string): string {
        return p === "" ? "" : "file://" + p.split("/").map(encodeURIComponent).join("/");
    }

    function samePath(u: string, p: string): bool {
        const strip = s => s.length > 1 && s.endsWith("/") ? s.substring(0, s.length - 1) : s;
        return strip(decodeURIComponent(u.replace(/^file:\/\//, ""))) === strip(p);
    }

    function problem(file: string): string {
        if (!file.startsWith("/"))
            return `not an absolute path: ${file}`;
        const dot = file.lastIndexOf(".");
        const ext = dot > file.lastIndexOf("/") ? file.substring(dot + 1).toLowerCase() : "";
        if (!formats.includes(ext))
            return `not an image this shell reads (${formats.join(", ")}): ${file}`;
        return "";
    }

    function warnOnce(key: string, text: string): void {
        Log.warnOnce("wallpaper", key, text);
    }

    // Without the preview: the output's own pick under perScreen, else the shared one
    function pathFor(output: string): string {
        if (config.perScreen && output !== "" && (outputs[output] ?? "") !== "")
            return outputs[output];
        return path;
    }

    function shownFor(output: string): string {
        if (previewPath !== "" && (previewOutput === "" || previewOutput === output))
            return previewPath;
        return pathFor(output);
    }

    // Picks `p` for `output` (perScreen) or all. Returns "ok" or the path's problem; whether it
    // loads is checked afterwards (a warning if not).
    function set(p: string, output: string): string {
        return put(p, output, false);
    }

    // For every output, dropping their own picks; returns like set()
    function setAll(p: string): string {
        return put(p, "", true);
    }

    function put(p: string, output: string, clear: bool): string {
        const file = Paths.expand(p);
        const wrong = problem(file);
        if (wrong !== "") {
            console.warn("wallpaper:", wrong);
            return wrong;
        }
        probe(file, () => whenReady(() => commit(file, output, clear)));
        return "ok";
    }

    // Next (1) or previous (-1) image after what `output` shows; from outside the folder the
    // first or last
    function step(delta: int, output: string): void {
        whenReady(() => {
            const n = items.length;
            if (n === 0)
                return;
            const i = items.findIndex(it => it.path === pathFor(output));
            const j = i < 0 ? (delta > 0 ? 0 : n - 1) : ((i + delta) % n + n) % n;
            set(items[j].path, output);
        });
    }

    function random(output: string): void {
        whenReady(() => {
            const p = randomOther(pathFor(output));
            if (p !== "")
                set(p, output);
        });
    }

    // "" with fewer than two images
    function randomOther(current: string): string {
        const others = items.filter(it => it.path !== current);
        if (items.length < 2 || others.length === 0)
            return "";
        return others[Math.floor(Math.random() * others.length)].path;
    }

    function rotate(): void {
        const shared = randomOther(path);
        if (shared === "")
            return;
        set(shared, "");
        if (!config.perScreen)
            return;
        for (const s of Quickshell.screens) {
            const p = s.name !== "" ? randomOther(pathFor(s.name)) : "";
            if (p !== "")
                set(p, s.name);
        }
    }

    function preview(p: string, output: string): void {
        previewHeld = false;
        previewPath = p;
        previewOutput = config.perScreen ? output : "";
    }

    // A preview being picked stays until that pick is checked
    function stopPreview(): void {
        if (previewPath !== "" && probes.some(pr => pr.file === previewPath)) {
            previewHeld = true;
            return;
        }
        previewHeld = false;
        previewPath = "";
        previewOutput = "";
    }

    function whenReady(f: var): void {
        if (ready)
            f();
        else
            pending = pending.concat([f]);
    }

    onReadyChanged: {
        if (!ready)
            return;
        const waiting = pending;
        pending = [];
        for (const f of waiting)
            f();
    }

    // `clear`: drop the outputs' own picks too
    function commit(file: string, output: string, clear: bool): void {
        if (config.perScreen && output !== "") {
            const next = Object.assign({}, outputs);
            next[output] = file;
            outputs = next;
        } else {
            path = file;
            if (clear)
                outputs = {};
        }
        save();
    }

    function save(): void {
        if (!stateRead || broken)
            return;
        stateFile.setText(JSON.stringify({
            path: path,
            outputs: outputs
        }));
    }

    function probe(file: string, done: var): void {
        probes = probes.concat([
            {
                file: file,
                done: done
            }
        ]);
        if (probes.length === 1)
            probeImage.source = url(file);
    }

    function probed(ok: bool): void {
        const p = probes[0];
        probes = probes.slice(1);
        probeImage.source = "";
        if (ok)
            p.done();
        else
            console.warn("wallpaper: can't load", p.file, "- nothing changed");
        if (previewHeld && !probes.some(pr => pr.file === previewPath))
            stopPreview();
        if (probes.length > 0)
            probeImage.source = url(probes[0].file);
    }

    // { path, outputs }, empty for an empty file, null when not in this format
    function parse(text: string): var {
        if (text.trim() === "")
            return {
                path: "",
                outputs: {}
            };
        let data;
        try {
            data = JSON.parse(text);
        } catch (e) {
            return null;
        }
        if (data === null || typeof data !== "object" || Array.isArray(data))
            return null;
        const p = data.path ?? "";
        const outs = data.outputs ?? {};
        if (typeof p !== "string" || outs === null || typeof outs !== "object" || Array.isArray(outs))
            return null;
        const out = {};
        for (const k of Object.keys(outs)) {
            if (typeof outs[k] === "string" && outs[k] !== "")
                out[k] = outs[k];
        }
        return {
            path: p,
            outputs: out
        };
    }

    function loaded(data: var): void {
        if (data === null) {
            broken = true;
            console.warn("wallpaper:", statePath, "is not a wallpaper state file; picks last until the shell exits, the file stays as it is");
        } else {
            path = data.path;
            outputs = data.outputs;
        }
        stateRead = true;
    }

    // While the folder is reread the last list stays, so the picker doesn't flash empty
    function relist(): void {
        if (!listed) {
            itemsCurrent = false;
            return;
        }
        const out = [];
        for (let i = 0; dirExists && i < folder.count; i++)
            out.push({
                path: folder.get(i, "filePath"),
                name: folder.get(i, "fileName")
            });
        items = out;
        itemsCurrent = true;
    }

    onListedChanged: {
        if (!listed)
            itemsCurrent = false;
        Qt.callLater(relist);
    }
    onDirChanged: checkDir()
    Component.onCompleted: checkDir()

    // One at a time; one that ends after the setting changed starts the next
    function checkDir(): void {
        if (dirCheck.running)
            return;
        checkingDir = dir;
        dirCheck.command = ["test", "-d", dir];
        dirCheck.running = true;
    }

    Process {
        id: dirCheck

        onExited: code => {
            if (root.checkingDir !== root.dir) {
                Qt.callLater(root.checkDir);
                return;
            }
            root.dirExists = code === 0;
            root.checkedDir = root.checkingDir;
        }
    }

    FolderListModel {
        id: folder

        folder: root.url(root.dir)
        nameFilters: root.formats.map(f => "*." + f)
        caseSensitive: false
        sortCaseSensitive: false
        showDirs: false

        onCountChanged: Qt.callLater(root.relist)
        onStatusChanged: Qt.callLater(root.relist)
        onDataChanged: Qt.callLater(root.relist)
        onModelReset: Qt.callLater(root.relist)
    }

    // Decodes a pick small to see that it loads
    Image {
        id: probeImage

        asynchronous: true
        cache: false
        sourceSize.width: 64
        sourceSize.height: 64
        onStatusChanged: {
            if (root.probes.length === 0 || source.toString() === "")
                return;
            if (status === Image.Ready)
                root.probed(true);
            else if (status === Image.Error)
                root.probed(false);
        }
    }

    FileView {
        id: stateFile

        // Only this shell writes it
        watchChanges: false
        printErrors: false
        onLoaded: root.loaded(root.parse(text()))
        onLoadFailed: root.loaded(root.parse(""))
        // Folder 0700 and empty file 600 before the read (FileView would use the umask)
        Component.onCompleted: Paths.prepare(root.stateDir, [root.statePath], code => {
            if (code !== 0)
                console.warn("wallpaper: could not create", root.statePath);
            stateFile.path = root.statePath;
        })
    }

    Timer {
        running: root.moduleOn && root.ready && root.config.rotate === "timed" && root.items.length > 1
        repeat: true
        interval: root.config.interval * 60000
        onTriggered: root.rotate()
    }

    // "login": exit 0 writes this boot's marker and picks, 1 means picked already
    readonly property bool loginRoll: moduleOn && ready && config.rotate === "login"

    onLoginRollChanged: if (loginRoll)
        loginCheck.running = true

    Process {
        id: loginCheck

        command: ["sh", "-c", 'umask 077; mkdir -p "$1" || exit 2; b=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null); [ -f "$2" ] && [ "$(cat "$2")" = "$b" ] && exit 1; printf "%s\\n" "$b" > "$2" || exit 2', "sh", root.runDir, root.loginMarker]
        onExited: code => {
            if (code === 1)
                return;
            if (code !== 0)
                console.warn("wallpaper: could not write", root.loginMarker, "- the next start picks again");
            root.rotate();
        }
    }
}

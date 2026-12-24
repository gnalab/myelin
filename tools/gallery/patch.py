# Builds the gallery's shell config from the package's shell: the gallery shell.qml, the fixture services
# (tools/gallery/services/ and theme/, modules/<name>/gallery/ of the source shell/) in place of the
# backend-facing ones, and counted edits of shipped files (a moved anchor fails the build instead of rendering
# stale code).
#
# Usage: patch.py [--offscreen] <package shell dir> <source shell dir> <out> <tools/gallery dir> <images dir>
# --offscreen: also ClippingRectangle as a clipped Rectangle (the software renderer doesn't draw its shader).
import os
import re
import shutil
import sys

args = sys.argv[1:]
offscreen = args[0] == "--offscreen"
if offscreen:
    args = args[1:]
src, source, out, gallery, images = args

shutil.copytree(src, out)
for root, dirs, files in os.walk(out):
    os.chmod(root, 0o755)
    for f in files:
        os.chmod(os.path.join(root, f), 0o644)


def edit(path, old, new, count=1):
    p = os.path.join(out, path)
    s = open(p).read()
    n = s.count(old)
    assert n == count, f"{path}: {n} x {old!r}, expected {count}"
    open(p, "w").write(s.replace(old, new))


def find(name, module=None):
    """The path of the one file called `name` in the shell, wherever it
    lives (core or a module's folder). With `module`, a file of that module:
    None while the shell has no such module folder (a build without it)."""
    if module is not None and not os.path.isdir(os.path.join(out, "modules", module)):
        return None
    hits = sorted(
        os.path.relpath(os.path.join(root, name), out)
        for root, dirs, files in os.walk(out)
        if name in files
    )
    assert len(hits) == 1, f"{name}: {len(hits)} files of that name, expected 1: {hits}"
    return hits[0]


# The fixture services replace these files (same folder, name and interface)
for folder in ["services", "theme"]:
    fixtures = sorted(
        f for f in os.listdir(os.path.join(gallery, folder)) if f.endswith(".qml")
    )
    for f in fixtures:
        target = os.path.join(out, folder, f)
        assert f == "Fixture.qml" or os.path.exists(target), (
            f"{folder}/{f}: no such file in the shell"
        )
        shutil.copy(os.path.join(gallery, folder, f), target)
        os.chmod(target, 0o644)

# ... and a module's fixtures (modules/<name>/gallery/X.qml of the source shell/, not installed) its files of
# the same name; a module the package leaves out is skipped
modules = os.path.join(source, "modules")
for m in sorted(os.listdir(modules)) if os.path.isdir(modules) else []:
    folder = os.path.join(modules, m, "gallery")
    if not os.path.isdir(folder) or not os.path.isdir(os.path.join(out, "modules", m)):
        continue
    for f in sorted(os.listdir(folder)):
        assert f.endswith(".qml"), (
            f"modules/{m}/gallery/{f}: a module's gallery/ holds only fixtures (.qml)"
        )
        target = os.path.join(out, "modules", m, f)
        assert os.path.exists(target), (
            f"modules/{m}/gallery/{f}: no such file in the module"
        )
        shutil.copy(os.path.join(folder, f), target)
        os.chmod(target, 0o644)

# Backends only the replaced services used
for f in ["Niri.qml", "HyprlandIpc.qml"]:
    os.remove(os.path.join(out, "services", f))
store = find("NotificationStore.qml", "notifications")
if store:
    os.remove(os.path.join(out, store))

# The fixture tray items are plain objects
item = find("TrayItem.qml", "tray")
if item:
    edit(
        item,
        "    required property SystemTrayItem item",
        "    required property var item",
    )
    edit(item, "import Quickshell.Services.SystemTray\n", "")

# Fixture notifications have actions without a live notification
entry = find("NotificationEntry.qml", "notifications")
if entry:
    edit(
        entry,
        "    readonly property var actions: notif ? notif.actions : []",
        "    property var fixtureActions: []\n    readonly property var actions: notif ? notif.actions : fixtureActions",
    )

# The real Apps over the fixture's desktop entries; Quickshell's scans of the real ones don't rebuild it
apps = find("Apps.qml", "launcher")
if apps:
    edit(
        apps,
        "    readonly property var applications: DesktopEntries.applications.values",
        "    readonly property var applications: Fixture.apps",
    )
    edit(apps, "        target: DesktopEntries\n", "        target: null\n")

# The Theme panel's export lines under a fixed home, not the run's temporary state folder
edit(
    find("ThemeView.qml"),
    "    readonly property string exportDir: Paths.theme",
    '    readonly property string exportDir: "/home/you/.local/state/myelin/theme"',
)

# scenarios.json with its looks expanded, which --list and finish.py read too
shutil.copy(os.path.join(gallery, "shell.qml"), os.path.join(out, "shell.qml"))
os.makedirs(os.path.join(out, "gallery"))
for f in ["world.json", "launcher-usage.json", "launcher-history.json"]:
    shutil.copy(os.path.join(gallery, f), os.path.join(out, "gallery", f))
sys.dont_write_bytecode = True
sys.path.insert(0, gallery)
import expand  # noqa: E402

assert (
    expand.main(
        [
            os.path.join(gallery, "scenarios.json"),
            os.path.join(out, "gallery", "scenarios.json"),
        ]
    )
    == 0
), "scenarios.json: see above"
shutil.copytree(images, os.path.join(out, "gallery", "images"))
for root, dirs, files in os.walk(out):
    os.chmod(root, 0o755)
    for f in files:
        os.chmod(os.path.join(root, f), 0o644)

if offscreen:
    # A Rectangle that clips; its children go to the Rectangle itself, not to a contentItem
    clipping = re.compile(r"^( *)(.*)\bClippingRectangle \{\n", re.M)
    swapped = 0
    for root, dirs, files in os.walk(out):
        for f in files:
            if not f.endswith(".qml"):
                continue
            p = os.path.join(root, f)
            s = open(p).read()
            s, n = clipping.subn(
                lambda m: f"{m[1]}{m[2]}Rectangle {{\n{m[1]}    clip: true\n", s
            )
            if n:
                open(p, "w").write(s)
                swapped += n
    assert swapped > 0, "no ClippingRectangle to swap: drop this edit"
    # Found by name, in the core or a module's folder
    edit(
        find("NotificationIcon.qml"),
        "root.radius > 0 ? rounded.contentItem : root",
        "root.radius > 0 ? rounded : root",
    )

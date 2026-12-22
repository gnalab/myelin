# probes.py <shell copy> <variant>: log lines in a copy of the installed
# shell (an offscreen copy, lib/shell.sh's shellcopy) for what the lifecycle
# suite counts; files found by name, each edit exactly once.
#   "PROBE created <Name>" when a module singleton is created (Audio, Media,
#   Network, Bluez, Wallpapers, Brightness, Power, Apps, Calculator,
#   Clipboard, Tray, Notifications); Clipboard also "PROBE watch on|off" each
#   time its watcher turns wanted or not and "PROBE list" each time it reads a
#   list;
#   Notifications "PROBE server up|down" with its NotificationServer.
#   services/ProbeLog.qml (touched from shell.qml, so it exists in every
#   variant: the probe modules count their life events there).
# Variants: none (no probe module), probe (probe + probe_noen laid in), dup
# (probe only), look (probe_look, probe_look_a and probe_look_b: two sections
# of the shared panel look and an IPC that reads it; the display and
# wallpaper modules, look's own sections, left out), bare (none without the
# display and wallpaper modules: no section for look). The copy's
# modulelist/ is edited as by hand for each module added or left out.
# dup-target: the probe's target turned into the core one "settings" (the
# run-time backstop must warn).
import os
import re
import shutil
import sys

out, variant = sys.argv[1:3]
here = os.path.dirname(os.path.realpath(__file__))
if variant == "dup-target":
    p = os.path.join(out, "modules", "probe", "Main.qml")
    s = open(p).read()
    assert s.count('target: "probe"') == 1
    open(p, "w").write(s.replace('target: "probe"', 'target: "settings"'))
    sys.exit(0)


def find(name):
    hits = []
    for root, dirs, files in os.walk(out):
        dirs[:] = [d for d in dirs if d != "gallery"]
        if name in files:
            hits.append(os.path.join(root, name))
    assert len(hits) == 1, (name, hits)
    return hits[0]


def edit(name, old, new):
    p = find(name)
    s = open(p).read()
    assert s.count(old) == 1, (name, s.count(old), old)
    open(p, "w").write(s.replace(old, new))


def warn(text):
    return 'console.warn("PROBE ' + text + '")'


for name in [
    "Audio",
    "Media",
    "Network",
    "Bluez",
    "Power",
    "Calculator",
    "Tray",
    "Notifications",
]:
    edit(
        name + ".qml",
        "Singleton {\n    id: root\n",
        "Singleton {\n    id: root\n    Component.onCompleted: "
        + warn("created " + name)
        + "\n",
    )
edit(
    "Wallpapers.qml",
    "    Component.onCompleted: checkDir()\n",
    "    Component.onCompleted: {\n        "
    + warn("created Wallpapers")
    + ";\n        checkDir();\n    }\n",
)
edit(
    "Brightness.qml",
    "    Component.onCompleted: Qt.callLater(() => {\n",
    "    Component.onCompleted: Qt.callLater(() => {\n        "
    + warn("created Brightness")
    + ";\n",
)
edit(
    "Apps.qml",
    "    Component.onCompleted: rebuild()\n",
    "    Component.onCompleted: {\n        "
    + warn("created Apps")
    + ";\n        rebuild();\n    }\n",
)
edit(
    "Clipboard.qml",
    "    Component.onCompleted: {\n        syncWatcher();\n",
    "    Component.onCompleted: {\n        "
    + warn("created Clipboard")
    + ";\n        syncWatcher();\n",
)
edit(
    "Clipboard.qml",
    '        wanted: root.watching && Tools.available("wl-paste")\n',
    '        wanted: root.watching && Tools.available("wl-paste")\n'
    + '        onWantedChanged: console.warn("PROBE watch " + (wanted ? "on" : "off"))\n',
)
edit(
    "Clipboard.qml",
    '            command = ["sh", root.script, "list", p];\n',
    "            "
    + warn("list")
    + ';\n            command = ["sh", root.script, "list", p];\n',
)
edit(
    "Notifications.qml",
    "        NotificationServer {\n",
    "        NotificationServer {\n            Component.onCompleted: "
    + warn("server up")
    + "\n            Component.onDestruction: "
    + warn("server down")
    + "\n",
)

shutil.copy(
    os.path.join(here, "ProbeLog.qml"), os.path.join(out, "services", "ProbeLog.qml")
)
edit(
    "shell.qml",
    "ShellRoot {\n    id: root\n",
    "ShellRoot {\n    id: root\n\n    readonly property int probeLogTouch: ProbeLog.created\n",
)


def list_edit(name, old, new):
    p = os.path.join(out, "modulelist", name)
    s = open(p).read()
    assert s.count(old) == 1, (p, s.count(old), old)
    open(p, "w").write(s.replace(old, new))


def drop_blocks(name, head, marker, alias=None):
    """modulelist/<name> without each block that starts with the line `head`
    (its indent included) and holds `marker`, and without the import of the
    module `alias`."""
    p = os.path.join(out, "modulelist", name)
    s = open(p).read()
    i = 0
    while (i := s.find("\n" + head + "\n", i)) >= 0:
        depth, k = 0, s.index("{", i)
        while True:
            depth += {"{": 1, "}": -1}.get(s[k], 0)
            if depth == 0:
                break
            k += 1
        end = k + 2 if s[k + 1 : k + 3] == "\n\n" else k + 1
        if marker in s[i:k]:
            s = s[:i] + s[end:]
        else:
            i = k
    if alias:
        s = re.sub(r"(?m)^import qs\.modules\.\w+ as %s\n" % alias, "", s)
    open(p, "w").write(s)


# add(<module>, main, view, sections): the module's lines in the lists;
# sections: the panel's section Repeaters it takes over, (old module, old
# type, old section index, its type, its section index) each, so the gates
# keep their text
def add(m, main=False, view=None, sections=()):
    imp = "import qs.modules.%s as M_%s\n" % (m, m)
    list_edit("Modules.qml", "import qs.registry\n", "import qs.registry\n" + imp)
    list_edit("Modules.qml", "all: [\n", "all: [\n        M_%s.Module {},\n" % m)
    if main:
        list_edit("Mains.qml", "import qs.services\n", "import qs.services\n" + imp)
        list_edit(
            "Mains.qml",
            "Scope {\n",
            'Scope {\n    LazyLoader {\n        active: Settings.moduleOn("%s")\n\n'
            "        M_%s.Main {}\n    }\n\n" % (m, m),
        )
    if view or sections:
        list_edit(
            "Panels.qml", "import qs.island.views\n", "import qs.island.views\n" + imp
        )
    if view:
        list_edit(
            "Panels.qml",
            "    anchors.fill: parent\n",
            "    anchors.fill: parent\n\n    Repeater {\n"
            '        model: Settings.moduleOn("%s") ? 1 : 0\n\n        M_%s.%s {\n            id: %sView\n'
            '            viewId: "%s"\n            active: root.current === %sView\n        }\n    }\n'
            % (m, m, view, m, m, m),
        )
    for old, old_type, old_index, section, index in sections:
        line = 'Settings.moduleOn("%s") ? 1 : 0\n\n                M_%s.%s {\n                    order: Modules.sectionOrder("%s", %d)\n'
        list_edit(
            "Panels.qml",
            line % (old, old, old_type, old, old_index),
            line % (m, m, section, m, index),
        )


mods = {
    "none": [],
    "probe": ["probe", "probe_noen"],
    "dup": ["probe"],
    "look": ["probe_look", "probe_look_a", "probe_look_b"],
    "bare": [],
}[variant]
for m in mods:
    shutil.copytree(os.path.join(here, "modules", m), os.path.join(out, "modules", m))
# The modules with sections of look (display, wallpaper) left out: the look
# probes alone in the panel (in display's two section Repeaters); bare, no
# section for look at all
if variant == "look":
    add("probe_look_b", sections=[("display", "KeyboardSection", 0, "ProbeLookB", 0)])
    add("probe_look_a", sections=[("display", "DisplaySection", 1, "ProbeLookA", 0)])
    add("probe_look", main=True)
    list_edit(
        "Panels.qml",
        'Settings.moduleOn("display") || Settings.moduleOn("wallpaper")',
        'Settings.moduleOn("probe_look_a") || Settings.moduleOn("probe_look_b")',
    )
if variant == "bare":
    drop_blocks("Panels.qml", "    Repeater {", "SharedPanelView {")
if variant in ("look", "bare"):
    for m in ("display", "wallpaper"):
        shutil.rmtree(os.path.join(out, "modules", m))
        for name, head in (
            ("Mains.qml", "    LazyLoader {"),
            ("Panels.qml", "            Repeater {"),
        ):
            drop_blocks(name, head, "M_%s." % m, "M_%s" % m)
    p = os.path.join(out, "modulelist", "Modules.qml")
    s = re.sub(
        r"(?m)^(import qs\.modules\.(display|wallpaper) .*|        M_(display|wallpaper)\.Module \{\},?)\n",
        "",
        open(p).read(),
    )
    open(p, "w").write(re.sub(r",(\n    \])", r"\1", s))
# (each added first: the last added leads the lists)
if variant == "probe":
    add("probe_noen", main=True)
if variant in ("probe", "dup"):
    add("probe", main=True, view="ProbeView")

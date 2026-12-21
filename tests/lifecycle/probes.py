# probes.py <shell copy> <variant>: log lines in a copy of the installed
# shell (an offscreen copy, lib/shell.sh's shellcopy) for what the lifecycle
# suite counts; files found by name, each edit exactly once.
#   "PROBE created <Name>" when a module singleton is created (Audio, Media,
#   Network, Bluez, Wallpapers, Brightness, Power, Apps, Calculator,
#   Clipboard, Tray, Notifications); Clipboard also "PROBE watch on|off" each
#   time it syncs its watcher and "PROBE list" each time it reads a list;
#   Notifications "PROBE server up|down" with its NotificationServer.
#   services/ProbeLog.qml (touched from shell.qml, so it exists in every
#   variant: the probe modules count their life events there).
# Variants: none (no probe module), probe (probe + probe_noen laid in), dup
# (probe only), look (probe_look, probe_look_a and probe_look_b: two sections
# of the shared panel look and an IPC that reads it; the display and
# wallpaper modules, look's own sections, left out), bare (none without the
# display and wallpaper modules: no section for look). dup-target, after generating: the probe's target turned into
# the core one "settings", which gen.py would refuse (the run-time backstop
# must warn).
import os, shutil, sys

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


for name in ["Audio", "Media", "Network", "Bluez", "Power", "Calculator", "Tray", "Notifications"]:
    edit(name + ".qml", "Singleton {\n    id: root\n",
         "Singleton {\n    id: root\n    Component.onCompleted: " + warn("created " + name) + "\n")
edit("Wallpapers.qml", "    Component.onCompleted: checkDir()\n",
     "    Component.onCompleted: {\n        " + warn("created Wallpapers") + ";\n        checkDir();\n    }\n")
edit("Brightness.qml", "    Component.onCompleted: Qt.callLater(() => {\n",
     "    Component.onCompleted: Qt.callLater(() => {\n        " + warn("created Brightness") + ";\n")
edit("Apps.qml", "    Component.onCompleted: rebuild()\n",
     "    Component.onCompleted: {\n        " + warn("created Apps") + ";\n        rebuild();\n    }\n")
edit("Clipboard.qml", "    Component.onCompleted: {\n        if (runtimeBase",
     "    Component.onCompleted: {\n        " + warn("created Clipboard") + ";\n        if (runtimeBase")
edit("Clipboard.qml", "    function syncWatcher(): void {\n",
     "    function syncWatcher(): void {\n        console.warn(\"PROBE watch \" + (watching ? \"on\" : \"off\"));\n")
edit("Clipboard.qml", "            command = [\"sh\", root.script, \"list\", p];\n",
     "            " + warn("list") + ";\n            command = [\"sh\", root.script, \"list\", p];\n")
edit("Notifications.qml", "        NotificationServer {\n",
     "        NotificationServer {\n            Component.onCompleted: " + warn("server up")
     + "\n            Component.onDestruction: " + warn("server down") + "\n")

shutil.copy(os.path.join(here, "ProbeLog.qml"), os.path.join(out, "services", "ProbeLog.qml"))
edit("shell.qml", "ShellRoot {\n    id: root\n",
     "ShellRoot {\n    id: root\n\n    readonly property int probeLogTouch: ProbeLog.created\n")
mods = {"none": [], "probe": ["probe", "probe_noen"], "dup": ["probe"],
        "look": ["probe_look", "probe_look_a", "probe_look_b"], "bare": []}[variant]
for m in mods:
    shutil.copytree(os.path.join(here, m), os.path.join(out, "modules", m))
# The modules with sections of look (display, wallpaper) left out: the look
# probes alone in the panel; bare, no section for look at all
if variant in ("look", "bare"):
    for m in ("display", "wallpaper"):
        shutil.rmtree(os.path.join(out, "modules", m))

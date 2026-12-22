# targets.py <shell copy> [module...]: the IPC targets a boot of the copy
# without a settings file lists, read from its files (sorted, space-separated,
# a trailing space, as test.sh's targets()): every `target: "<name>"` outside
# modules/, and a module's Main.qml targets while it is on by default (no
# declared <name>.enable Key, or one with value true). The modules named
# after the copy are left out (the probes, which each variant checks itself).
import os
import re
import sys

shell, skip = sys.argv[1], set(sys.argv[2:])
TARGET = re.compile(r'(?m)^[ \t]*target: "([^"]+)"[ \t]*$')
found = []
for root, dirs, files in os.walk(shell):
    rel = os.path.relpath(root, shell).split(os.sep)
    if rel[0] == "modules":
        dirs[:] = []
        continue
    for f in files:
        if f.endswith(".qml"):
            found += TARGET.findall(open(os.path.join(root, f)).read())
modules = os.path.join(shell, "modules")
for m in sorted(os.listdir(modules)) if os.path.isdir(modules) else []:
    main = os.path.join(modules, m, "Main.qml")
    if m in skip or not os.path.isfile(main):
        continue
    manifest = open(os.path.join(modules, m, "Module.qml")).read()
    declared = re.search(
        r'key: "%s\.enable"[^}]*?value: (true|false)' % re.escape(m), manifest
    )
    if declared is None or declared.group(1) == "true":
        found += TARGET.findall(open(main).read())
print(" ".join(sorted(found)) + " ")

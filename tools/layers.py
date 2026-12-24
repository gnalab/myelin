#!/usr/bin/env python3
"""Checks who imports whom in shell/: each folder belongs to a layer, and a layer imports only the
layers ALLOWED names, plus three rules: only modulelist/ imports a module (and no module another),
nothing outside island/ and shell.qml imports island/surfaces, and a piece in ui/ never reads a
service.

Reads every `import qs.<folder>` line and every relative `import "<path>"` line (`.import` in
JavaScript too) of the .qml and .js files; a module's gallery stand-ins count as the module.

A break listed in KNOWN is a note; any other break fails. A KNOWN entry that no longer occurs fails
too: the list only shrinks.

Usage: python3 -I layers.py <shell dir>
"""

import os
import re
import sys
from pathlib import Path

UI = ["ui/widgets", "ui/controls", "ui/patterns"]
ISLAND = ["island", "island/surfaces"]

# Each layer and the layers it may import (besides Qt, Quickshell and itself)
ALLOWED = {
    "lib": [],
    "registry": ["modulelist"],
    "modulelist": ["registry", "settings", "island", "modules"],
    "settings": ["lib", "registry", "modulelist"],
    "services": ["lib", "settings"],
    "theme": ["lib", "settings", "services"],
    "ui/widgets": ["lib", "theme"],
    "ui/controls": ["lib", "theme", "ui/widgets"],
    "ui/patterns": ["lib", "theme", "ui/widgets", "ui/controls"],
    "island": [
        "lib",
        "registry",
        "settings",
        "services",
        "theme",
        *UI,
        "modulelist",
        "panels",
        *ISLAND,
    ],
    "island/surfaces": [
        "lib",
        "registry",
        "settings",
        "services",
        "theme",
        *UI,
        "modulelist",
        "panels",
        *ISLAND,
    ],
    "panels": ["lib", "registry", "settings", "services", "theme", *UI, "island"],
    "modules": ["lib", "registry", "settings", "services", "theme", *UI, "island"],
    "lock": ["lib", "settings", "services", "theme", *UI, "island"],
    "shell.qml": None,  # anything
}

# Accepted breaks, (file, imported layer): each with the reason it stays
KNOWN = {}

IMPORT = re.compile(r'^\s*\.?import\s+(?:(qs(?:\.\w+)+)|"([^"]+)")')


def layer_of(rel, root):
    """The layer of a file or folder (a path relative to the shell dir), or None."""
    if rel == "shell.qml":
        return rel
    is_file = (root / rel).is_file()
    parts = rel.split("/")[:-1] if is_file else rel.split("/")
    if not parts:
        return None
    if (
        parts[0] in ("ui", "island")
        and len(parts) > 1
        and "/".join(parts[:2]) in ALLOWED
    ):
        return "/".join(parts[:2])
    if parts[0] == "modules":
        return "modules" if len(parts) > 1 else None
    return parts[0] if parts[0] in ALLOWED and parts[0] != "ui" else None


def module_of(rel):
    parts = rel.split("/")
    return parts[1] if parts[0] == "modules" and len(parts) > 1 else None


def rule_break(rel, layer, target, target_rel):
    """The rule an import breaks, or None."""
    if (
        target == "modules"
        and layer != "modulelist"
        and module_of(target_rel) != module_of(rel)
    ):
        return "only modulelist/ imports a module"
    if target == "island/surfaces" and layer not in [*ISLAND, "shell.qml"]:
        return "only island/ and shell.qml import island/surfaces"
    if layer in UI and target == "services":
        return "a piece in ui/ shows what it is given; it never reads a service"
    may = ALLOWED[layer]
    if may is None or target == layer:
        return None
    if target in may:
        return None
    return "%s may import: %s" % (layer, ", ".join(may) or "nothing")


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__.strip().splitlines()[-1])
    root = Path(sys.argv[1]).resolve()
    errors, seen = [], set()

    files = sorted(p for p in root.rglob("*") if p.suffix in (".qml", ".js"))
    for path in files:
        rel = path.relative_to(root).as_posix()
        layer = layer_of(rel, root)
        if layer is None:
            errors.append(
                "shell/%s: in no layer; give its folder one in tools/layers.py" % rel
            )
            continue
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            match = IMPORT.match(line)
            if not match:
                continue
            if match.group(1):
                target_rel = "/".join(match.group(1).split(".")[1:])
                if not (root / target_rel).is_dir():
                    errors.append(
                        "shell/%s:%d: imports %s, which is no folder of shell/"
                        % (rel, number, match.group(1))
                    )
                    continue
            else:
                # A stand-in replaces a file of its module, so it imports from there
                home = re.sub(r"^(modules/[^/]+)/gallery$", r"\1", os.path.dirname(rel))
                target_rel = os.path.normpath(os.path.join(home, match.group(2)))
                if target_rel.startswith("..") or not (root / target_rel).exists():
                    errors.append(
                        "shell/%s:%d: imports %s, which is no file of shell/"
                        % (rel, number, match.group(2))
                    )
                    continue
            target = layer_of(target_rel, root)
            if target is None:
                errors.append(
                    "shell/%s:%d: imports shell/%s, which is in no layer"
                    % (rel, number, target_rel)
                )
                continue
            why = rule_break(rel, layer, target, target_rel)
            if why is None:
                continue
            message = "shell/%s:%d: %s imports %s; %s" % (
                rel,
                number,
                layer,
                target,
                why,
            )
            if (rel, target) in KNOWN:
                seen.add((rel, target))
                print("note: %s (known, ends at %s)" % (message, KNOWN[(rel, target)]))
            else:
                errors.append(message)

    for rel, target in sorted(set(KNOWN) - seen):
        errors.append(
            "layers.py: shell/%s no longer imports %s; remove it from KNOWN"
            % (rel, target)
        )

    for error in errors:
        print(error)
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()

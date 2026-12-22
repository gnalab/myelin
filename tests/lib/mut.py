#!/usr/bin/env python3
"""Mutations of a suite: tests/<suite>/mutations.json, an object
  { "<name>": [[<file>, <old>, <new>, <count>], ...], ... }
<file> is a path in the shell folder (shell/ in the repo, share/myelin in the
package: "services/Settings.qml"), or a repo path outside shell/
("nix/settings-check/config.sh") for a suite that copies those files as the repo lays
them out; <old> must be in it exactly <count> times
(default 1; the fourth item may be left out), each replaced by <new>. A
mutation is a bug the suite must catch: run with it, the suite must fail.

  mut.py list <mutations.json> [<repo path>...]
      the names, one per line; with paths (as `git diff --name-only` gives
      them, e.g. shell/services/Settings.qml) only the mutations of those files
  mut.py apply <mutations.json> <name> <dir>
      applies the edits of <name> whose file is in <dir> (a copy a suite
      made: a whole shell, a light config, the gallery's config); prints
      "applied <name> <file>" per edit. An edit whose file is there but whose
      <old> isn't, <count> times, is an error (exit 4: the anchor is gone,
      the mutation needs a new one), never silently skipped.
"""

import json
import os
import sys


def load(path):
    with open(path, encoding="utf-8") as f:
        table = json.load(f)
    for name, edits in table.items():
        if not edits:
            sys.exit(f"mut.py: {path}: mutation {name} has no edit")
        for e in edits:
            if len(e) not in (3, 4) or not all(isinstance(x, str) for x in e[:3]):
                sys.exit(
                    f"mut.py: {path}: mutation {name}: an edit is [file, old, new, count?], not {e!r}"
                )
    return table


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "list":
        table = load(sys.argv[2])
        paths = sys.argv[3:]
        for name, edits in table.items():
            if not paths or any(
                "shell/" + e[0] in paths or e[0] in paths for e in edits
            ):
                print(name)
    elif cmd == "apply":
        table = load(sys.argv[2])
        name, root = sys.argv[3], sys.argv[4]
        if name not in table:
            sys.exit(f"mut.py: no mutation {name}")
        for e in table[name]:
            f, old, new = e[:3]
            count = e[3] if len(e) > 3 else 1
            p = os.path.join(root, f)
            if not os.path.isfile(p):
                continue
            with open(p, encoding="utf-8") as fh:
                s = fh.read()
            n = s.count(old)
            if n != count:
                print(
                    f"NOT APPLIED {name}: {f} has {n} matches (want {count}) of {old[:80]!r}"
                )
                sys.exit(4)
            os.chmod(p, 0o644)
            with open(p, "w", encoding="utf-8") as fh:
                fh.write(s.replace(old, new))
            print(f"applied {name} {f}")
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()

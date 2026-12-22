#!/usr/bin/env python3
"""golden.py <cases.qml's log> <home dir> <out.txt> [golden.txt]
Writes the cases' text (the defaults, then per case what the engine made of
it: problems, warnings, the merge's log lines, the values that differ from
the defaults, the dock's sections) to out.txt, the home dir written $H.
With golden.txt: one line per case, "PASS cases: <name>" when its block is
the same in both, else "FAIL cases: <name> :: " and the first difference;
cases only in one of them fail too. `tests/run.sh --update settings` copies
out.txt over golden.txt (after a change on purpose: review its diff).
"""

import json
import re
import sys


def blocks(log, home):
    out, cur = [("defaults", [])], None
    for line in open(log, errors="replace"):
        line = line.rstrip("\n").replace(home, "$H")
        m = re.search(r"qml: (DEFAULT|CASE|USER|SYSTEM|DUMP) (.*)$", line)
        if m:
            kind, rest = m.groups()
            if kind == "DEFAULT":
                out[0][1].append("default " + rest)
            elif kind == "CASE":
                if rest == "(end)":
                    cur = None
                    continue
                cur = []
                out.append((rest, cur))
            elif kind in ("USER", "SYSTEM") and cur is not None:
                cur.append(kind.lower() + " " + rest)
            elif kind == "DUMP" and cur is not None:
                d = json.loads(rest)
                cur += ["problem " + p for p in d["problems"]]
                cur += ["warning " + w for w in d["warnings"]]
                cur += ["value " + k + " = " + json.dumps(v) for k, v in d["changed"]]
                if d["dock"] is not None:
                    cur.append("dock " + json.dumps(d["dock"]))
            continue
        if cur is not None and "settings: " in line:
            cur.append("log " + line[line.index("settings: ") :])
    return out


def text(bs):
    return "".join(
        f"## {name}\n" + "".join(line + "\n" for line in lines) for name, lines in bs
    )


def parse(path):
    bs, cur = [], None
    for line in open(path):
        line = line.rstrip("\n")
        if line.startswith("## "):
            cur = []
            bs.append((line[3:], cur))
        elif cur is not None:
            cur.append(line)
    return bs


def main():
    log, home, out = sys.argv[1:4]
    got = blocks(log, home)
    with open(out, "w") as f:
        f.write(text(got))
    if len(sys.argv) < 5:
        return
    want = dict(parse(sys.argv[4]))
    seen = set()
    for name, lines in got:
        seen.add(name)
        if name not in want:
            print(
                f"FAIL cases: {name} :: not in golden.txt (a new case: tests/run.sh --update settings)"
            )
        elif want[name] != lines:
            w = want[name]
            diff = next(
                (
                    f"line {i + 1}: got {a!r} want {b!r}"
                    for i, (a, b) in enumerate(zip(lines, w))
                    if a != b
                ),
                None,
            )
            if diff is None:
                longer = lines if len(lines) > len(w) else w
                diff = f"got {len(lines)} lines want {len(w)}, first extra: {longer[min(len(lines), len(w))]!r}"
            print(f"FAIL cases: {name} :: {diff}")
        else:
            print(f"PASS cases: {name}")
    for name in want:
        if name not in seen:
            print(
                f"FAIL cases: {name} :: in golden.txt, not run (a case or a rule gone)"
            )


if __name__ == "__main__":
    main()

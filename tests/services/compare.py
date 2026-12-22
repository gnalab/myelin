# compare.py <logs dir> [name...] [--write]: turns each <scenario>.log and unit.log
# (+ .fake) into events "<ms after t0>\t<text>" (<logs>/<name>.events) and
# compares them with expected/<name>: the same texts, as often, each within
# TOL ms. --write stores the events as the expectations instead (review them
# before keeping them). Prints "PASS services: <name>" or "FAIL services:
# <name> :: <mismatches>" per log.
import datetime
import os
import re
import sys

here = os.path.dirname(os.path.realpath(__file__))
sys.path.insert(0, here)
from scen import SCEN  # noqa: E402

TOL = 250
NOISE = [
    "Fontconfig",
    "Signal QQmlEngine::quit()",
    "Detected locale",
    "Could not register app ID",
    "Failed to start IPC server",
]
logs = sys.argv[1]
write = "--write" in sys.argv
exp_dir = os.path.join(here, "expected")
# "<date> <time> <LEVEL>[ <category>]: <text>"
LINE = re.compile(
    r"^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d{3})\s+(\w+)(?: ([\w.]+))?: (.*)$"
)


def stamp(s):
    return (
        datetime.datetime.strptime(s, "%Y-%m-%d %H:%M:%S.%f")
        .replace(tzinfo=datetime.timezone.utc)
        .timestamp()
        * 1000
    )


def events(name):
    raw, t0, off = [], None, None
    for line in open(os.path.join(logs, name + ".log"), errors="replace"):
        m = LINE.match(line.rstrip("\n"))
        if not m:
            continue
        t, level, cat, text = stamp(m[1]), m[2], m[3], m[4]
        if text.startswith("EV t0 "):
            t0 = int(text[6:])
            off = t0 - t
            continue
        if level == "DEBUG" and text.startswith("EV "):
            raw.append((t, text[3:]))
        elif level in ("WARN", "ERROR", "CRITICAL", "FATAL"):
            if any(n in text for n in NOISE):
                continue
            f = re.match(r'Process failed to start.*Command: QList\("([^"]*)"', text)
            if f:
                raw.append((t, "failstart " + f[1]))
            elif cat == "qml":
                raw.append((t, "warn " + text))
            else:
                raw.append((t, f"unexpected {cat or ''}: {text}"))
    assert t0 is not None, f"{name}: no t0"
    ev = [(round(t + off - t0), x) for t, x in raw]
    for line in open(os.path.join(logs, name + ".fake")):
        ms, x = line.rstrip("\n").split(" ", 1)
        ev.append((int(ms) - t0, x))
    ev.sort()
    return ev


def read(path):
    out = []
    for line in open(path):
        t, x = line.rstrip("\n").split("\t", 1)
        out.append((int(t), x))
    return out


def diff(exp, act):
    """Mismatches: texts with other counts, or a time off by more than TOL."""
    bad = []
    texts = sorted({x for _, x in exp} | {x for _, x in act})
    for x in texts:
        a = sorted(t for t, y in exp if y == x)
        b = sorted(t for t, y in act if y == x)
        if len(a) != len(b):
            bad.append(f"{x!r}: expected {len(a)}x at {a}, got {len(b)}x at {b}")
        elif any(abs(p - q) > TOL for p, q in zip(a, b)):
            bad.append(f"{x!r}: expected at {a}, got at {b}")
    return bad


names = [a for a in sys.argv[2:] if a != "--write"] or list(SCEN) + ["unit"]
for name in names:
    ev = events(name)
    with open(os.path.join(logs, name + ".events"), "w") as f:
        f.writelines(f"{t}\t{x}\n" for t, x in ev)
    path = os.path.join(exp_dir, name)
    if write:
        os.makedirs(exp_dir, exist_ok=True)
        with open(path, "w") as f:
            f.writelines(f"{t}\t{x}\n" for t, x in ev)
        continue
    bad = diff(read(path), ev)
    print(
        f"FAIL services: {name} :: " + "; ".join(bad)
        if bad
        else f"PASS services: {name}"
    )

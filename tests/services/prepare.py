# prepare.py <work dir> <name>: makes <work>/fake (plans) and <work>/bin (the fakes
# on PATH, the scenario's missing ones left out) for scenario <name> ("unit"
# for the unit phase); prints
# "<svc>|<timeline json>|<timeout s>".
import json
import os
import shutil
import sys

here = os.path.dirname(os.path.realpath(__file__))
sys.path.insert(0, here)
from scen import SCEN  # noqa: E402

work, name = sys.argv[1:3]
fake, fb = os.path.join(work, "fake"), os.path.join(work, "bin")
for d in (fake, fb):
    if os.path.exists(d):
        shutil.rmtree(d)
    os.makedirs(d)

UNIT_PLANS = {
    "jn": ["echo out; echo err >&2; exit 3"],
    "jc": ["sleep 0.3"],
    "jh": ["sleep 0.2"],
    "pc": ["sleep 0.05; exit 1"] * 4 + ["sleep 1.2; exit 1", "exec sleep 1000"],
    "pcr": ["exec sleep 1000"],
    "prs": ["exec sleep 1000"],
    "pg": ["sleep 0.05; exit 1"],
    "pgl": [
        "printf 'a\\n\\nb\\n'; printf 'e1\\n\\ne2\\n' >&2; sleep 0.2; exit 0",
        "sleep 0.1; exit 0",
    ],
    "pw": ["sleep 0.05; exit 1", "exec sleep 1000"],
    "pcb": ["exec sleep 1000"],
    "pdyn": ["sleep 0.2; exit 1", "exec sleep 1000"],
    "pdynb": ["sleep 0.2; exit 1", "exec sleep 1000"],
    "pre": ["sleep 0.1; exit 1", "sleep 0.1; exit 1", "exec sleep 1000"],
    "prst": ["exec sleep 1000", "sleep 0.2; exit 1", "exec sleep 1000"],
    "prc": ["sleep 0.1; exit 1", "sleep 0.1; exit 1", "exec sleep 1000"],
}

if name == "unit":
    plans, missing, out = UNIT_PLANS, [], "unit|[]|30"
else:
    s = SCEN[name]
    plans, missing = s.get("plans", {}), s.get("missing", [])
    svc = "spectrum" if name.startswith("sp-") else "gnome"
    end = max(t for t, a in s["timeline"]) / 1000
    out = f"{svc}|{json.dumps(s['timeline'])}|{int(end) + 15}"
for p, lines in plans.items():
    for line in lines:
        assert "\n" not in line, (p, line)
    open(os.path.join(fake, p + ".plan"), "w").write("\n".join(lines) + "\n")
# The fakes on this run's PATH (tests/fakes/bin/fake, as $FAKEBIN has it)
for tool in ("cava", "dconf", "fake"):
    if tool in missing:
        continue
    shutil.copy(os.path.join(os.environ["FAKEBIN"], "fake"), os.path.join(fb, tool))
    os.chmod(os.path.join(fb, tool), 0o755)
print(out)

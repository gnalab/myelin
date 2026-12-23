# The short names of keyboard layouts for services/Xkb.qml, run by the build over xkeyboard-config's rules:
#   python3 xkb-layouts.py <out.json> <evdev.xml> [<evdev.extras.xml> ...]
# One JSON object: each layout's and variant's description (as niri reports it, "English (US)") to its
# shortDescription ("en"); a variant without one takes its layout's; the first file wins.
import json
import sys
import xml.etree.ElementTree as ET

names = {}


def add(item, fallback):
    desc = (item.findtext("description") or "").strip()
    short = (item.findtext("shortDescription") or "").strip() or fallback
    if desc and short:
        names.setdefault(desc, short)
    return short


for path in sys.argv[2:]:
    for layout in ET.parse(path).getroot().iter("layout"):
        item = layout.find("configItem")
        if item is None:
            continue
        short = add(item, "")
        for variant in layout.iter("variant"):
            vitem = variant.find("configItem")
            if vitem is not None:
                add(vitem, short)

with open(sys.argv[1], "w", encoding="utf-8") as out:
    json.dump(names, out, ensure_ascii=False, sort_keys=True, indent=1)
    out.write("\n")

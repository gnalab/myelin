# python3 export-check.py <state>/theme: the theme export's rendered files, each parsed as its app reads
# it and holding colors.json's roles; prints one line per problem, nothing when all is well.
import configparser
import json
import re
import sys
import tomllib

d = sys.argv[1]
roles = {
    k: v["color"] for k, v in json.load(open(f"{d}/colors.json"))["myelin"].items()
}
HEX = re.compile(r"^#[0-9a-f]{6}$")
problems = []


def read(name):
    try:
        text = open(f"{d}/{name}").read()
    except OSError as e:
        problems.append(f"{name}: {e.strerror}")
        return ""
    if text.strip() == "" or "{{" in text or "}}" in text:
        problems.append(f"{name}: empty or not rendered")
    return text


def want(name, what, got, role):
    if got != roles[role]:
        problems.append(f"{name}: {what} {got!r}, not {role} {roles[role]!r}")


# The lines that aren't blank or comments
def lines(text, comment="#"):
    return [
        line.strip()
        for line in text.splitlines()
        if line.strip() and not line.strip().startswith(comment)
    ]


# GTK: only @define-color <name> #rrggbb; statements
for name in ("gtk4.css", "gtk3.css"):
    text = re.sub(r"/\*.*?\*/", "", read(name), flags=re.S)
    colours = {}
    for line in lines(text):
        m = re.fullmatch(r"@define-color ([a-z_]+) (#[0-9a-f]{6});", line)
        if m:
            colours[m[1]] = m[2]
        else:
            problems.append(f"{name}: not a colour definition: {line}")
    want(name, "accent_bg_color", colours.get("accent_bg_color"), "accent")
    want(name, "window_fg_color", colours.get("window_fg_color"), "ink")

# qt6ct: [ColorScheme] with 21 colours per group
qt = configparser.ConfigParser(interpolation=None)
qt.read_string(read("qt6ct-colors.conf"))
for group in ("active_colors", "inactive_colors", "disabled_colors"):
    cs = [c.strip() for c in qt.get("ColorScheme", group, fallback="").split(",")]
    if len(cs) != 21 or not all(HEX.match(c) for c in cs):
        problems.append(f"qt6ct-colors.conf: {group} not 21 colours: {cs}")
    elif group == "active_colors":
        want("qt6ct-colors.conf", "Window", cs[10], "ground")
        want("qt6ct-colors.conf", "Highlight", cs[12], "accent")

# kitty: `<option> #rrggbb` lines
kitty = {}
for line in lines(read("kitty.conf")):
    k, _, v = line.partition(" ")
    if not HEX.match(v):
        problems.append(f"kitty.conf: not an option and a colour: {line}")
    kitty[k] = v
want("kitty.conf", "background", kitty.get("background"), "ground")
want("kitty.conf", "foreground", kitty.get("foreground"), "ink")

# Ghostty: `<key> = #rrggbb` lines
ghostty = {}
for line in lines(read("ghostty.conf")):
    k, _, v = (p.strip() for p in line.partition("="))
    if not HEX.match(v):
        problems.append(f"ghostty.conf: not a key and a colour: {line}")
    ghostty[k] = v
want("ghostty.conf", "background", ghostty.get("background"), "ground")
want("ghostty.conf", "cursor-color", ghostty.get("cursor-color"), "accent")

# Alacritty: TOML, colours.primary
try:
    al = tomllib.loads(read("alacritty.toml"))
    want(
        "alacritty.toml",
        "primary.background",
        al["colors"]["primary"]["background"],
        "ground",
    )
    want(
        "alacritty.toml",
        "primary.foreground",
        al["colors"]["primary"]["foreground"],
        "ink",
    )
except (tomllib.TOMLDecodeError, KeyError) as e:
    problems.append(f"alacritty.toml: {e!r}")

# foot (its own check passed): the dark and light themes alike, colours without "#"
foot = configparser.ConfigParser(interpolation=None)
foot.read_string(read("foot.ini"))
for section in ("colors-dark", "colors-light"):
    want(
        "foot.ini",
        f"[{section}] background",
        "#" + foot.get(section, "background", fallback=""),
        "ground",
    )

# niri (its own check passed): the focus ring's active colour
m = re.search(
    r'focus-ring \{[^}]*?\n\s*active-color "(#[0-9a-f]{6})"', read("niri.kdl")
)
want("niri.kdl", "focus-ring active-color", m and m[1], "accent")

# Hyprland (its Lua ran): the active border
m = re.search(r'active_border = "rgb\(([0-9a-f]{6})\)"', read("hyprland.lua"))
want("hyprland.lua", "active_border", m and "#" + m[1], "accent")

print("\n".join(problems))

# The scenarios of the services suite: per scenario the fake plans (one shell line per
# run, the last repeats), the fakes left out (not on PATH), the theme source at
# start and the driver's timeline ([ms after t0, action]).
# Actions: "want 1|0" (Spectrum.wanted), "rewant" (want 0 then 1 in one go),
# "theme <source>", "toggle" (theme x then gnome in one go), "rm <fake>",
# "kill <plan>" (SIGTERM to the plan's last pid), "end".
I = "/org/gnome/desktop/interface/"


def q(s):
    """A shell single-quoted word."""
    return "'" + s.replace("'", "'\"'\"'") + "'"


def pr(text):
    """printf of text, its newlines as \\n so the plan line stays one line."""
    assert "%" not in text and "\\" not in text
    return "printf " + q(text.replace("\n", "\\n"))


SCEN = {
    # Spectrum
    "sp-normal": dict(plans={"cava": [pr("cava title\n10;50;100;\n") + "; sleep 0.3; " + pr("20;40;\n") + "; exec sleep 1000"]},
                      timeline=[[300, "want 1"], [2500, "want 0"], [3500, "end"]]),
    "sp-glue": dict(plans={"cava": [pr("cava title\n\n10;20;\n") + "; exec sleep 1000"]},
                    timeline=[[300, "want 1"], [2000, "want 0"], [2500, "end"]]),
    "sp-stop": dict(plans={"cava": [pr("30;30;\n") + "; sleep 0.2; " + pr("40;40;\n") + "; exec sleep 1000"]},
                    timeline=[[300, "want 1"], [1200, "want 0"], [4500, "end"]]),
    "sp-toggle": dict(plans={"cava": [pr("30;30;\n") + "; exec sleep 1000"]},
                      timeline=[[300, "want 1"], [1200, "rewant"], [2500, "want 0"], [3500, "want 1"], [4500, "want 0"],
                                [5000, "end"]]),
    "sp-recover": dict(plans={"cava": [pr("10;10;\n") + "; echo 'err A' >&2; sleep 0.5; exit 3",
                                       pr("20;20;\n") + "; exec sleep 1000"]},
                       timeline=[[300, "want 1"], [4000, "want 0"], [4500, "end"]]),
    "sp-giveup": dict(plans={"cava": [f"echo boom{i} >&2; sleep 0.3; exit 1" for i in range(1, 6)]},
                      timeline=[[300, "want 1"], [4000, "want 0"], [4500, "want 1"], [8000, "end"]]),
    "sp-missing": dict(missing=["cava"], timeline=[[300, "want 1"], [3500, "end"]]),
    "sp-lasterror": dict(plans={"cava": ["echo errA >&2; sleep 0.3; exit 1", "sleep 0.3; exit 1"]},
                         timeline=[[300, "want 1"], [3500, "end"]]),
    # GnomeTheme (theme.source "gnome" from the start)
    "gn-normal": dict(theme="gnome", plans={
        "dconf-read-color-scheme": ["echo \"'prefer-light'\"", "echo \"'prefer-dark'\""],
        "dconf-read-accent-color": ["echo \"'purple'\"", ":"],
        # Two keys in one write: the empty line between them comes glued to the second path
        "dconf-watch": ["sleep 0.5; " + pr(f"{I}accent-color\n  'green'\n\n{I}color-scheme\n  'default'\n\n")
                        + "; sleep 0.5; " + pr(f"{I}accent-color\n  unset\n\n")
                        + "; sleep 0.5; " + pr(f"{I}\n\n") + "; exec sleep 1000"]},
        timeline=[[2500, "end"]]),
    "gn-retry": dict(theme="gnome", plans={
        "dconf-read-color-scheme": ["echo \"'prefer-light'\"", "echo \"'prefer-dark'\"", "echo \"'default'\""],
        "dconf-read-accent-color": ["echo \"'purple'\"", "echo \"'teal'\"", "echo \"'red'\""],
        "dconf-watch": ["sleep 0.5; exit 1", "sleep 0.5; exit 1", "exec sleep 1000"]},
        timeline=[[22500, "end"]]),
    "gn-missing": dict(theme="gnome", missing=["dconf"], timeline=[[1500, "end"]]),
    "gn-toggle": dict(theme="gnome", plans={
        "dconf-read-color-scheme": ["echo \"'prefer-dark'\""],
        "dconf-read-accent-color": ["echo \"'blue'\""],
        "dconf-watch": ["exec sleep 1000"]},
        timeline=[[1000, "toggle"], [12000, "kill dconf-watch"], [23000, "end"]]),
    "gn-stale": dict(theme="gnome", plans={
        "dconf-read-color-scheme": ["echo \"'prefer-dark'\""],
        "dconf-read-accent-color": ["echo \"'blue'\""],
        "dconf-watch": ["exec sleep 1000"]},
        timeline=[[1000, "theme x"], [1500, "rm dconf"], [2000, "theme gnome"], [13000, "end"]]),
    "gn-readfail": dict(theme="gnome", plans={
        "dconf-read-color-scheme": ["sleep 0.3; exit 1"],
        "dconf-read-accent-color": ["sleep 0.3; exit 1"],
        # Two folder lines 0.1 s apart: the second while the reads of the first still run
        "dconf-watch": ["sleep 0.5; " + pr(f"{I}\n\n") + "; sleep 0.1; " + pr(f"{I}\n\n") + "; exec sleep 1000"]},
        timeline=[[2000, "end"]]),
    "gn-off": dict(theme="x", plans={
        "dconf-read-color-scheme": ["echo \"'prefer-dark'\""],
        "dconf-read-accent-color": ["echo \"'blue'\""],
        "dconf-watch": ["exec sleep 1000"]},
        timeline=[[500, "theme gnome"], [1500, "theme x"], [2500, "end"]]),
}
